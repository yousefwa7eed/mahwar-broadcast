import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/avatar_config.dart';
import 'last_account_store.dart';
import 'phone_utils.dart';

class ProfileData extends Equatable {
  final String fullName;
  final String? phoneNumber;
  final String? email;
  final String? nationalId;
  final String? role;
  final String? avatarId;
  final String? avatarUrl;

  /// وقت تجميد الحساب (null = غير مجمّد). يُقرأ من `profiles.frozen_at` ولا
  /// يُحسب محليًا — الخادم هو مصدر الحقيقة.
  final DateTime? frozenAt;

  /// الدور صار provider إداريًا ولم يكمل بيانات المزوّد بعد. الخادم يضبطها
  /// عند التحويل، وcomplete_provider_setup يطفئها. التوجيه يقرأها من هنا.
  final bool providerSetupRequired;

  const ProfileData({
    this.fullName = '',
    this.phoneNumber,
    this.email,
    this.nationalId,
    this.role,
    this.avatarId,
    this.avatarUrl,
    this.frozenAt,
    this.providerSetupRequired = false,
  });

  const ProfileData.empty() : this();

  bool get isFrozen => frozenAt != null;

  ProfileData copyWith({
    String? fullName,
    String? phoneNumber,
    String? email,
    String? nationalId,
    String? role,
    String? avatarId,
    String? avatarUrl,
    DateTime? frozenAt,
    bool? providerSetupRequired,
  }) {
    return ProfileData(
      fullName: fullName ?? this.fullName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      nationalId: nationalId ?? this.nationalId,
      role: role ?? this.role,
      avatarId: avatarId ?? this.avatarId,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      frozenAt: frozenAt ?? this.frozenAt,
      providerSetupRequired:
          providerSetupRequired ?? this.providerSetupRequired,
    );
  }

  /// نسخة بصورة رمزية محددة — تسمح بالرجوع إلى `null` (لا صورة)، بخلاف
  /// [copyWith] الذي يتجاهل القيم الفارغة.
  ProfileData withAvatar(String? avatarId) {
    return ProfileData(
      fullName: fullName,
      phoneNumber: phoneNumber,
      email: email,
      nationalId: nationalId,
      role: role,
      avatarId: avatarId,
      avatarUrl: avatarUrl,
      frozenAt: frozenAt,
      providerSetupRequired: providerSetupRequired,
    );
  }

  @override
  List<Object?> get props => [
    fullName,
    phoneNumber,
    email,
    nationalId,
    role,
    avatarId,
    avatarUrl,
    frozenAt,
    providerSetupRequired,
  ];
}

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();
  @override
  List<Object?> get props => [];
}

class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested();
}

class ProfileUpdated extends ProfileEvent {
  final ProfileData profile;
  const ProfileUpdated(this.profile);
  @override
  List<Object?> get props => [profile];
}

class ProfileReset extends ProfileEvent {
  const ProfileReset();
}

abstract class ProfileState extends Equatable {
  const ProfileState();
  @override
  List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {
  const ProfileInitial();
}

class ProfileLoading extends ProfileState {
  const ProfileLoading();
}

class ProfileLoaded extends ProfileState {
  final ProfileData profile;
  const ProfileLoaded(this.profile);
  @override
  List<Object?> get props => [profile];
}

class ProfileError extends ProfileState {
  final String message;
  const ProfileError(this.message);
  @override
  List<Object?> get props => [message];
}

class ProfileCubit extends Cubit<ProfileState> {
  final SupabaseClient _client = Supabase.instance.client;

  /// اشتراك مستمع `onAuthStateChange`. يُخزَّن ليُلغى في [close] — بدون ذلك
  /// يبقى المستمع حيًّا بعد إغلاق الـ cubit (تسريب/أحداث مكررة).
  StreamSubscription<AuthState>? _authSub;

  /// اشتراك حي على صف البروفايل نفسه: تعديل الاسم/الصورة/الرقم أو التجميد من
  /// جهاز آخر ينعكس هنا فوراً بدل انتظار إعادة فتح الشاشات أو تشغيل التطبيق.
  RealtimeChannel? _profileChannel;
  String? _profileChannelUserId;
  Timer? _profileReloadDebounce;

  ProfileCubit() : super(const ProfileInitial()) {
    _listenToAuthChanges();
  }

  void _listenToAuthChanges() {
    _authSub = _client.auth.onAuthStateChange.listen((authState) {
      final event = authState.event;
      if (event == AuthChangeEvent.signedIn ||
          event == AuthChangeEvent.initialSession) {
        loadProfile();
      } else if (event == AuthChangeEvent.signedOut) {
        _teardownProfileChannel();
        emit(const ProfileInitial());
      }
    });
  }

  /// يفتح قناة Realtime على صف المستخدم وحده (RLS تسمح بصفّه فقط). التعديلات
  /// المتتابعة تُجمَّع في جلب واحد بعد هدوء قصير.
  void _ensureProfileChannel(String userId) {
    if (_profileChannel != null && _profileChannelUserId == userId) return;
    _teardownProfileChannel();
    _profileChannelUserId = userId;
    try {
      _profileChannel = _client
          .channel('profile-self-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'profiles',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'id',
              value: userId,
            ),
            callback: (_) {
              _profileReloadDebounce?.cancel();
              _profileReloadDebounce = Timer(
                const Duration(milliseconds: 350),
                () => unawaited(loadProfile(silent: true)),
              );
            },
          )
          .subscribe();
    } catch (e) {
      // بيئات بلا Realtime (اختبارات): نكمل بالجلب اليدوي فقط.
      debugPrint('[ProfileCubit] realtime subscribe failed: $e');
      _profileChannel = null;
      _profileChannelUserId = null;
    }
  }

  void _teardownProfileChannel() {
    _profileReloadDebounce?.cancel();
    _profileReloadDebounce = null;
    try {
      _profileChannel?.unsubscribe();
    } catch (_) {}
    _profileChannel = null;
    _profileChannelUserId = null;
  }

  /// يلغي الاشتراكات قبل إغلاق الـ cubit.
  @override
  Future<void> close() async {
    await _authSub?.cancel();
    _authSub = null;
    _teardownProfileChannel();
    return super.close();
  }

  /// جلب واحد قيد التنفيذ يُشارك بين كل الطالبين — يمنع طلبين متزامنين
  /// لنفس البروفايل عند الإقلاع (main + حدث initialSession + شاشة الحساب).
  Future<void>? _inflight;

  /// [silent] تحديث خلفي مردّه حدث Realtime: فشل الشبكة فيه لا يقلب الواجهة
  /// لحالة خطأ، بل يُبقي آخر بروفايل معروف حتى تُنجح المحاولة التالية.
  Future<void> loadProfile({bool silent = false}) {
    final running = _inflight;
    if (running != null) return running;
    final future = _loadProfile(silent: silent);
    _inflight = future;
    return future.whenComplete(() {
      _inflight = null;
    });
  }

  Future<void> _loadProfile({required bool silent}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      emit(const ProfileInitial());
      return;
    }

    _ensureProfileChannel(userId);

    try {
      final response = await _client
          .from('profiles')
          .select(
            'full_name, phone_number, email, national_id, role, avatar_id, avatar_url, frozen_at, provider_setup_required',
          )
          .eq('id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 12));

      if (response == null) {
        emit(const ProfileLoaded(ProfileData()));
        return;
      }

      final frozenRaw = response['frozen_at'];
      final profile = ProfileData(
        fullName: response['full_name'] ?? '',
        phoneNumber: response['phone_number'],
        email: response['email'],
        nationalId: response['national_id'],
        role: response['role'],
        avatarId: response['avatar_id'],
        avatarUrl: response['avatar_url'],
        frozenAt: frozenRaw is String ? DateTime.tryParse(frozenRaw) : null,
        providerSetupRequired: response['provider_setup_required'] == true,
      );
      emit(ProfileLoaded(profile));
      unawaited(_cacheProfile(userId, profile));
      // تحميل مسبق لصورة الأفاتار: تظهر فوراً عند فتح شاشة الحساب.
      AvatarConfig.warmUp(profile.avatarUrl);
      unawaited(_rememberLastAccount(profile));
    } on TimeoutException {
      if (silent) return;
      // أوفلاين/شبكة متعثرة: نعرض آخر بروفايل محفوظ على الجهاز بدل شاشة
      // خطأ — البيانات المخزنة هي آخر ما أكده الخادم.
      if (await _emitCachedProfile(userId)) return;
      // مهلة أمان: لا نبقى على شاشة هيكل شيمر بلا نهاية — نتحول لخطأ
      // يُعرض مع زر إعادة المحاولة.
      emit(const ProfileError('profile_load_timeout'));
    } catch (e) {
      if (silent) return;
      if (await _emitCachedProfile(userId)) return;
      emit(ProfileError(e.toString()));
    }
  }

  /// آخر بروفايل ناجح يُخزَّن محليًا (بدون الرقم القومي/البريد — لا حاجة لهما
  /// أوفلاين، ولا داعي لتخزين بيانات حساسة في التفضيلات).
  static const _cachePrefix = 'profile_cache_v1:';

  Future<void> _cacheProfile(String userId, ProfileData p) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cachePrefix + userId,
        jsonEncode({
          'full_name': p.fullName,
          'phone_number': p.phoneNumber,
          'role': p.role,
          'avatar_id': p.avatarId,
          'avatar_url': p.avatarUrl,
          'frozen_at': p.frozenAt?.toIso8601String(),
          'provider_setup_required': p.providerSetupRequired,
          'saved_at': DateTime.now().toUtc().toIso8601String(),
        }),
      );
    } catch (_) {
      // الكاش رفاهية: فشله لا يمس الفتح العادي.
    }
  }

  Future<bool> _emitCachedProfile(String userId) async {
    final cached = await _cachedProfile(userId);
    if (cached == null) return false;
    emit(ProfileLoaded(cached));
    return true;
  }

  Future<ProfileData?> _cachedProfile(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachePrefix + userId);
      if (raw == null) return null;
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      return ProfileData(
        fullName: (map['full_name'] as String?) ?? '',
        phoneNumber: map['phone_number'] as String?,
        role: map['role'] as String?,
        avatarId: map['avatar_id'] as String?,
        avatarUrl: map['avatar_url'] as String?,
        frozenAt: map['frozen_at'] is String
            ? DateTime.tryParse(map['frozen_at'] as String)
            : null,
        providerSetupRequired: map['provider_setup_required'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshProfile() async {
    await loadProfile();
  }

  /// يحفظ اسم/رقم/دور الحساب محليًا لتلميح «العودة إلى حسابك» بعد إعادة
  /// التثبيت. الدور يُقبل فقط إن كان معروفًا، والرقم يُؤخذ من `profiles` ثم من
  /// جلسة GoTrue — ولا يُكتب شيء إن غاب أحدهما.
  Future<void> _rememberLastAccount(ProfileData profile) async {
    final role = profile.role;
    if (role == null) return;
    if (role != 'car_owner' && role != 'provider') return;
    final name = profile.fullName.trim();
    if (name.isEmpty) return;
    final rawPhone = profile.phoneNumber ?? _client.auth.currentUser?.phone;
    if (rawPhone == null || rawPhone.isEmpty) return;
    final phone = PhoneUtils.normalize(rawPhone);
    if (!PhoneUtils.isValidEgyptianMobile(phone)) return;
    await LastAccountStore().write(
      LastAccount(name: name, phone: phone, role: role),
    );
  }

  void updateProfile(ProfileData profile) {
    emit(ProfileLoaded(profile));
  }

  /// يعيد الحالة إلى الابتدائية — يُستدعى عند تسجيل الخروج حتى لا تبقى
  /// بيانات آخر مستخدم معروضة محليًا عند خروج أو دخول مستخدم آخر.
  void reset() => emit(const ProfileInitial());
}

import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../services/device_identity.dart';
import '../services/device_key.dart';
import 'account_exit_params.dart';
import 'change_password_error.dart';
import 'last_account_store.dart';
import 'national_id_utils.dart';
import 'phone_availability_params.dart';
import 'phone_utils.dart';
import 'session_revocation.dart';
import 'signup_identity_params.dart';

abstract class AuthService {
  User? get currentUser;
  Session? get currentSession;
  Stream<AuthState> get authStateChanges;

  Future<String?> getUserRole();

  /// يتحقق من صلاحية الجلسة الحالية لدى الخادم (`auth.getUser`) ويعيد المستخدم
  /// الخادمي. يرمي [AuthException] عند انتهاء/بطلان التوكن. تُرجع null إذا لم
  /// يكن هناك مستخدم.
  Future<User?> getServerUser();

  /// الدور من جدول `profiles.role` فقط — المصدر الموثوق الوحيد للتوجيه
  /// والـ Authorization. تُرجع null عند أي فشل أو غياب مستخدم، بلا أي رجوع
  /// إلى `user_metadata` (حتى لا يُوجَّه المزوّد إلى رئيسية مالك السيارة).
  Future<String?> getServerRole();

  /// هل رقم هاتف المستخدم الحالي موثَّق؟ يقرأ حالة `auth.users.phone_confirmed_at`
  /// عبر دالة الخادم `get_my_phone_verified` — المصدر الموثوق الوحيد (لا نعتمد
  /// على `profiles` ولا `user_metadata`). تُستخدم بواسطة بوابة التوجيه لتحويل
  /// الجلسات غير الموثّقة إلى شاشة التحقق.
  Future<bool> getMyPhoneVerified();

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String role,
    required String fullName,
    required String phoneNumber,
    String? nationalId,
    String? workshopName,
    String? address,
    double? latitude,
    double? longitude,
    String? supportScope,
    bool? hasVehicle,
    String? vehicleSpecs,
    String? vehicleMake,
    String? vehicleModel,
    int? vehicleYear,
    String? vehiclePlate,
    String? vehicleColor,
    List<String>? specializations,
    Map<String, dynamic>? vehicleMetadata,
    String? orgType,
    String? commercialRegNo,
    String? workMode,
  });

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  });

  Future<void> signOut();

  /// يطلب تحديثًا صريحًا لتوكن الجلسة الحالية. يُستخدم عند حدث
  /// `tokenRefreshFailed` لمحاولة واحدة بدل ترك الجلسة تنتهي — فشل الشبكة
  /// العابر لا يجوز أن يعني تسجيل خروج.
  Future<void> refreshSession();

  /// يسحب الجلسة من الجهاز محليًا فقط (بدون إبطال لدى الخادم) — احتياطي
  /// يُستخدم عند فشل [signOut] الشبكي/مهلة الـ best-effort حتى لا يبقى
  /// الجهاز مسجّل دخول أبدًا.
  Future<void> clearLocalSession();

  /// مسار رفض الجلسة من نقطة دخول مقيّدة بالدور: ينظّف الجهاز/الخادم ثم يُبطل
  /// الجلسة لدى الخادم فقط إن بقيت هي نفسها (لا يُبطل جلسة جديدة أنشأها
  /// المستخدم بعد الرفض). منفصل عن [signOut] حتى يبقى سلوك الخروج العادي كما هو.
  Future<void> signOutFromRejection();

  /// تنظيف الخروج الخلفي بعد خروج محلي فوري (استدعاء بلا انتظار من منسّق
  /// الخروج): يُبطل الجلسة الحالية وحدها لدى الخادم عبر `signOut(scope: local)`
  /// — **لا يمسّ جلسات الأجهزة الأخرى** (قرار المنتج: خروج جهاز لا يوقف نشاط
  /// مزوّد مسجّل دخوله على جهاز ثانٍ). يلتقط توكن الجلسة متزامنًا قبل مسحها
  /// محليًا، ثم يفصل مواضيع FCM عن الجهاز. صفّ الدفع يُنظَّف خادميًا عند تسجيل
  /// دخول الحساب التالي على نفس الجهاز (لا هنا) حتى لا يُقطع دفع حساب مشترك.
  Future<void> signOutInBackground();

  /// يحوّل identifier (إيميل أو رقم هاتف محلي) إلى الإيميل الحقيقي المرتبط
  /// بالحساب. يعيد null عندما يكون الإدخال فارغًا أو لا يوجد حساب مرتبط.
  Future<String?> resolveEmail(String identifier);

  /// هل رقم الهاتف المحلي متاح للربط بالحساب الحالي؟
  ///
  /// يقرأ الخادم `auth.users.phone` و`profiles.phone_number` معًا (لا `profiles`
  /// وحده) ويستثني حساب المستخدم الحالي. يرمي [PostgrestException] بأكواد
  /// الخادم (`INVALID_PHONE` / `TOO_MANY_LOOKUPS` / `NOT_AUTHENTICATED`) عند
  /// رفض الفحص — فلا يجوز تفسير الخطأ على أنه «متاح».
  Future<bool> isPhoneAvailable(String localPhone);

  /// هل الرقم القومي غير مسجّل في أي حساب؟ فحص حي قبل التسجيل — لأن GoTrue
  /// يستبدل خطأ `NATIONAL_ID_EXISTS` برسالة 500 عامة، فلا يمكن تمييز سبب
  /// الرفض من استجابة التسجيل نفسها.
  Future<bool> isNationalIdAvailable(String nationalId);

  /// هل رقم الهاتف غير مسجّل؟ النسخة القابلة للنداء قبل المصادقة (شاشة
  /// التسجيل)، بعكس `is_phone_available` التي تتطلب جلسة.
  Future<bool> isSignupPhoneAvailable(String localPhone);

  /// يضبط كلمة مرور جديدة للمستخدم الحالي (جلسة دخول OTP من استعادة كلمة المرور).
  Future<void> setNewPassword(String newPassword);

  /// يرسل كود OTP لتسجيل الدخول عبر SMS (استعادة كلمة المرور) إلى الرقم المحلي.
  /// [shouldCreateUser] = false في الخدمة حتى يرفض GoTrue الأرقام غير المسجّلة.
  Future<void> requestForgotPasswordOtp(String localPhone);

  /// يتحقق من كود OTP الخاص باستعادة كلمة المرور (OtpType.sms). يُنجز الدخول
  /// الفعلي (جلسة) عند النجاح فينسدل مسار تعيين كلمة مرور جديدة.
  Future<void> verifyForgotPasswordOtp({
    required String localPhone,
    required String otp,
  });

  /// يعيد إرسال كود OTP الخاص باستعادة كلمة المرور.
  Future<void> resendForgotPasswordOtp(String localPhone);

  /// يرسل كود OTP لتسجيل الدخول بالهاتف إلى **حساب موجود** — بلا إنشاء حساب
  /// جديد (`shouldCreateUser: false`). رقم بلا حساب يرفضه GoTrue، وتُعرض
  /// رسالة محايدة لا تكشف حالة الرقم.
  Future<void> requestLoginOtp(String localPhone);

  /// يتحقق من كود الدخول بالهاتف (OtpType.sms) — يُنجز الجلسة عند النجاح.
  Future<void> verifyLoginOtp({
    required String localPhone,
    required String otp,
  });

  /// يعيد إرسال كود الدخول بالهاتف.
  Future<void> resendLoginOtp(String localPhone);

  Future<String?> getUserName();

  /// يرسل رمز تحقق (OTP) إلى رقم هاتف المستخدم الحالي — نفس مسار الدخول —
  /// لتأكيد ملكية الرقم قبل تجميد الحساب أو حذفه. الحسابات كلها هاتفية، فلا
  /// معنى لاشتراط كلمة مرور غير موجودة (شرط حذف الحساب في المتجرين).
  Future<void> requestAccountOtp();

  /// يجمّد الحساب بعد التحقق من [otp] **على الخادم** داخل دالة `freeze-account`.
  /// التجميد قابل للتراجع وبياناته باقية؛ السبب اختياري. ترمي
  /// [DeleteAccountException] برمز الخطأ (INVALID_OTP / RATE_LIMITED /
  /// ACTIVE_ORDER_EXISTS / ALREADY_FROZEN) عند الرفض. عند النجاح تُغلق الجلسة
  /// محليًا لأن الحساب المجمّد لا يبقى داخل التطبيق.
  Future<void> freezeAccount({
    required String otp,
    String? reasonCode,
    String? reasonText,
  });

  /// يحذف حساب المستخدم الحالي بعد التحقق من [otp] **على الخادم** داخل دالة
  /// `delete-account` — التحقق في العميل وحده لا يكفي. ترمي
  /// [DeleteAccountException] برمز الخطأ (OTP_REQUIRED / INVALID_OTP /
  /// RATE_LIMITED) عند رفض التحقق.
  Future<void> deleteAccount({
    required String otp,
    String? reasonCode,
    String? reasonText,
  });

  /// يغيّر كلمة مرور المستخدم الحالي بعد التحقق من كلمة المرور الحالية.
  ///
  /// يتحقق أولًا من صحة [currentPassword] عبر تسجيل دخول على عميل Supabase
  /// معزول مؤقت (بلا تفعيل التحديث التلقائي، وبلا أي تخزين دائم) فلا تُلمس
  /// الجلسة الرئيسية إطلاقًا، ثم يضبط كلمة المرور الجديدة عبر `updateUser`
  /// على العميل الرئيسي. ترمي [ChangePasswordNoEmailException] إن لم يكن
  /// للحساب بريد إلكتروني، و[AuthException] برمز `invalid_credentials` عند خطأ
  /// كلمة المرور الحالية، وأكواد `same_password` / `weak_password` /
  /// `reauthentication_needed` من الخادم عند تحديث كلمة المرور.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// يربط رقم هاتف محلي (01xxxxxxxxx) بحساب المستخدم الحالي ويفعّل إرسال
  /// كود التحقق (phoneChange OTP) إليه.
  Future<void> attachPhone(String localPhone);

  /// يتحقق من كود OTP المرسل إلى الرقم المذكور (OtpType.phoneChange).
  Future<void> verifyPhoneOtp({
    required String localPhone,
    required String otp,
  });

  /// يعيد إرسال كود OTP الخاص بتفعيل الرقم.
  Future<void> resendPhoneOtp(String localPhone);

  /// يزامن الرقم المؤكَّد محليًا في جدول profiles.
  Future<void> syncPhoneToProfile(String localPhone);

  /// هل أُبطِلت **الجلسة الحالية** لـ [uid] من جهة الخادم (حظر أدمن ضبط
  /// `session_revoked_at`)؟
  ///
  /// القيمة القديمة لا تكفي: عمود الإشارة يبقى بقيمته بعد انتهاء حظر مؤقت،
  /// فالجلسة التي بدأت بعده شرعية. المقارنة في [isRevocationSignalForSession].
  ///
  /// تُرجع `null` عند تعذّر القراءة (فشل شبكة) — فالفشل لا يعني الإبطال، ولا
  /// يجوز أن يُخرج مستخدمًا بسبب انقطاع عابر.
  Future<bool?> isSessionRevoked(String uid);

  /// يبثّ `true` لحظة تحديث صف [uid] في `public.profiles` بإشارة إبطال تخصّ
  /// الجلسة الحالية (أحدث من بدايتها — إشارة قديمة من حظر انتهى تُتجاهل).
  ///
  /// هذا هو «قاطع الجلسة» الفوري: يصل حدث Realtime خلال لحظات من الحظر عوض
  /// انتظار انتهاء صلاحية الـ JWT. إلغاء الاشتراك يُغلق قناة Realtime التابعة.
  Stream<bool> watchSessionRevoked(String uid);

  /// هل عُزل **هذا الجهاز** من جهاز آخر (زر «تسجيل خروج هذا الجهاز» في
  /// تفاصيل إشعار الدخول)؟
  ///
  /// تُقرأ إشارة `device_revocations` لهذا الجهاز، وتُقارن بزمن بداية الجلسة
  /// بنفس قاعدة [isRevocationSignalForSession]: جلسة بدأت بعد الإشارة (دخول
  /// جديد بـ OTP على نفس الجهاز) شرعية. تُرجع `null` عند تعذّر القراءة حتى
  /// لا يُخرج انقطاعُ شبكةٍ عابرٌ المستخدم.
  Future<bool?> isDeviceRevoked();
}

class SupabaseAuthService extends AuthService {
  final SupabaseClient _client = Supabase.instance.client;

  @override
  User? get currentUser => _client.auth.currentUser;
  @override
  Session? get currentSession => _client.auth.currentSession;

  @override
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  @override
  Future<String?> getUserRole() async {
    if (currentUser == null) return null;

    final response = await _client
        .from('profiles')
        .select('role')
        .eq('id', currentUser!.id)
        .maybeSingle();

    return response?['role'] as String?;
  }

  @override
  Future<User?> getServerUser() async {
    final session = _client.auth.currentSession;
    if (session == null) return null;
    // توكن الوصول عمره ساعة، وgetUser لا يجدّده: طلبٌ بتوكن منتهٍ بعد ساعات
    // في الخلفية يُرفض من الخادم فيُقرأ كـ«جلسة منتهية» ويُطرد المستخدم ظلمًا
    // رغم صلاحية refresh token. نجدّد أولًا، وفشل الشبكة يمرّ للأعلى كخطأ
    // قابل لإعادة المحاولة (لا خروج).
    if (session.isExpired) {
      await _client.auth.refreshSession();
    }
    final res = await _client.auth.getUser();
    return res.user;
  }

  @override
  Future<String?> getServerRole() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    try {
      final response = await _client
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .maybeSingle();
      return response?['role'] as String?;
    } catch (_) {
      // فشل قراءة الدور من الخادم → null. لا رجوع إلى user_metadata إطلاقًا.
      return null;
    }
  }

  @override
  Future<bool> getMyPhoneVerified() async {
    final res = await _client.rpc('get_my_phone_verified');
    return res == true;
  }

  @override
  Future<bool?> isSessionRevoked(String uid) async {
    try {
      final row = await _client
          .from('profiles')
          .select('session_revoked_at')
          .eq('id', uid)
          .maybeSingle();
      return isRevocationSignalForSession(
        row?['session_revoked_at'],
        _currentSessionIssuedAt(),
      );
    } catch (e) {
      debugPrint('[AuthService] session revocation check failed: $e');
      return null;
    }
  }

  /// بداية الجلسة الحالية بساعة الخادم — مرجع مقارنة إشارة الإبطال.
  ///
  /// `iat` داخل توكن الوصول هو الأدق (يتجدد مع كل refresh فيبقى دائمًا في
  /// نفس ساعة `session_revoked_at`)، و`last_sign_in_at` احتياطًا لأنه يأتي من
  /// نفس استجابة GoTrue. لا نستخدم ساعة الجهاز مطلقًا حتى لا يحوّل انحرافها
  /// إشارة حظر حقيقية إلى قديمة أو العكس.
  DateTime? _currentSessionIssuedAt() {
    final token = _client.auth.currentSession?.accessToken;
    if (token != null) {
      final parts = token.split('.');
      if (parts.length == 3) {
        try {
          final payload = base64Url.normalize(parts[1]);
          final json = utf8.decode(base64Url.decode(payload));
          final iat = (jsonDecode(json) as Map<String, dynamic>)['iat'];
          if (iat is int) {
            return DateTime.fromMillisecondsSinceEpoch(iat * 1000, isUtc: true);
          }
        } catch (_) {
          // توكن غير متوقع — نكمل إلى last_sign_in_at.
        }
      }
    }
    final raw = _client.auth.currentUser?.lastSignInAt;
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }

  @override
  Future<bool?> isDeviceRevoked() async {
    final deviceId = await DeviceIdentity.instance.get();
    try {
      final raw = await _client.rpc(
        'my_device_revoked_at',
        params: {'p_device_id': deviceId},
      );
      return isRevocationSignalForSession(raw, _sessionSignedInAt());
    } catch (e) {
      debugPrint('[AuthService] device revocation check failed: $e');
      return null;
    }
  }

  /// بداية الجلسة الحالية لهذا الجهاز — `last_sign_in_at` أولًا لأنه لا
  /// يتغيّر مع تجديد التوكن (بخلاف `iat`)، فيبقى المرجع صالحًا طوال الجلسة.
  DateTime? _sessionSignedInAt() {
    final raw = _client.auth.currentUser?.lastSignInAt;
    final signedInAt = raw == null ? null : DateTime.tryParse(raw)?.toUtc();
    return signedInAt ?? _currentSessionIssuedAt();
  }

  @override
  Stream<bool> watchSessionRevoked(String uid) {
    final channel = _client.realtime.channel('session-watch:$uid');
    final controller = StreamController<bool>();

    channel.onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'profiles',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'id',
        value: uid,
      ),
      callback: (payload) {
        if (!isRevocationSignalForSession(
          payload.newRecord['session_revoked_at'],
          _currentSessionIssuedAt(),
        )) {
          return;
        }
        if (!controller.isClosed) controller.add(true);
      },
    );

    controller.onCancel = () async {
      // القناة قد تكون مغلقة مسبقًا — الإلغاء لا يجوز أن يرمي.
      try {
        channel.unsubscribe();
      } catch (_) {}
      await controller.close();
    };

    channel.subscribe();
    return controller.stream;
  }

  @override
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    required String role,
    required String fullName,
    required String phoneNumber,
    String? nationalId,
    String? workshopName,
    String? address,
    double? latitude,
    double? longitude,
    String? supportScope,
    bool? hasVehicle,
    String? vehicleSpecs,
    String? vehicleMake,
    String? vehicleModel,
    int? vehicleYear,
    String? vehiclePlate,
    String? vehicleColor,
    List<String>? specializations,
    Map<String, dynamic>? vehicleMetadata,
    String? orgType,
    String? commercialRegNo,
    String? workMode,
  }) async {
    return await _client.auth.signUp(
      email: email,
      password: password,
      data: {
        'role': role,
        'full_name': fullName,
        'phone_number': phoneNumber,
        'national_id': nationalId,
        'specializations': specializations,
        'workshop_name': workshopName,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'support_scope': supportScope,
        'has_vehicle': hasVehicle,
        'vehicle_specs': vehicleSpecs,
        'vehicle_make': vehicleMake,
        'vehicle_model': vehicleModel,
        'vehicle_year': vehicleYear,
        'vehicle_plate': vehiclePlate,
        'vehicle_color': vehicleColor,
        'org_type': orgType,
        'commercial_reg_no': commercialRegNo,
        'work_mode': workMode,
        ...?vehicleMetadata,
      },
    );
  }

  @override
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> signOut() async {
    await _detachDeviceTopics();
    // مسار الخروج العادي: الإبطال العام يبقى دائمًا (بلا حارس) — سلوك غير مُتغيّر.
    await _client.auth.signOut();
  }

  @override
  Future<void> refreshSession() async {
    await _client.auth.refreshSession();
  }

  @override
  Future<void> signOutFromRejection() async {
    final userId = _client.auth.currentUser?.id;
    await _detachDeviceTopics();
    // الحارس هنا فقط: لا نُبطل إن تغيّرت الجلسة (تسجيل دخول جديد بعد الرفض).
    if (userId != null && _client.auth.currentUser?.id == userId) {
      await _client.auth.signOut();
    }
  }

  /// يفصل الجهاز عن مواضيع FCM العامة (car_owners/providers) بأفضل جهد.
  ///
  /// لا يحذف توكن الدفع (`deleteToken()` ممنوع هنا: يُبطل توكن التثبيت كله
  /// لا صفّ هذا الحساب). تنظيف صفوف الحسابات الأخرى لنفس الجهاز يقع خادميًا
  /// داخل `register_device_token` عند تسجيل دخول الحساب التالي، فلا يبقى
  /// صفّ لحساب خارج يستقبل إشعاراته على هذا الجهاز بعد تبديله.
  Future<void> _detachDeviceTopics() async {
    try {
      await FirebaseMessaging.instance.unsubscribeFromTopic('car_owners');
      await FirebaseMessaging.instance.unsubscribeFromTopic('providers');
    } catch (e) {
      debugPrint('[AuthService] FCM topic unsubscribe failed: $e');
    }
  }

  @override
  Future<void> clearLocalSession() async {
    // `SignOutScope.local`: يزيل الجلسة من الجهاز (ويبث signedOut) ويطلب
    // إبطالها لدى الخادم بأفضل جهد — إن فشل الطلب الشبكي تبقى المحلية مُسحوبة.
    await _client.auth.signOut(scope: SignOutScope.local);
  }

  /// مهلة قصيرة لكل خطوة من تنظيف الخروج الخلفي، حتى لا تُعلّق العملية
  /// بلا فائدة عند بطء الشبكة/انقطاعها (العملية خلفية بلا انتظار أصلاً).
  static const Duration _backgroundStepTimeout = Duration(seconds: 3);

  @override
  Future<void> signOutInBackground() async {
    // بداية متزامنة قبل أي await — طالما الجلسة المحلية القديمة ما زالت
    // قائمة يلتقط gotrue توكنها متزامنًا (انظر أدناه). كل خطوة وراء مهلة
    // حتى لا تُعلّق العملية (الخلفية لا تُنتظَر من منسّق الخروج).
    //
    // 1) إبطال الجلسة الحالية وحدها لدى الخادم: `signOut(scope: local)` يقرأ
    //    `currentSession` متزامنًا في أول سطر له، فيلتقط توكن الجلسة
    //    القديمة، يمسح الجلسة المحلية محليًا، ثم يستدعي /logout بالتوكن
    //    القديم نفسه (بدون مفتاح خدمة/أدمن). `global` كان يُبطل جلسات كل
    //    الأجهزة فتتوقف أهلية المزوّد رغم وجود جهاز آخر نشط — ممنوع الآن.
    //    بعد ذلك لا يمسّ gotrue `currentSession` أبدًا — جلسة إعادة الدخول
    //    أثناء الشبكة تبقى سليمة. هذه الخطوة وحدها تنقل نجاح الخروج إلى
    //    المنسّق؛ فشلها يُرمى فيمنع عرض رسالة الخروج (الخروج المحلي تم فعلًا).
    await _client.auth
        .signOut(scope: SignOutScope.local)
        .timeout(_backgroundStepTimeout);
    // 2) فصل مواضيع FCM عن الجهاز — لا يحتاج جلسة. أفضل جهد. توكن الدفع
    //    نفسه يبقى مسجّلاً للحساب في device_tokens (انظر _detachDeviceTopics).
    await _detachDeviceTopics().timeout(_backgroundStepTimeout);
  }

  /// يحوّل رقمًا محليًا (01012345678) إلى الصيغة الدولية التي تتطلبها GoTrue
  /// (+201012345678).
  static String _toInternational(String localPhone) =>
      '+20${localPhone.substring(1)}';

  /// يضمن بادئة `+` لرقم آتٍ من `User.phone` (يُخزَّن بلا علامة زائد غالبًا).
  /// GoTrue يرفض رقمًا بلا صيغة E.164 في `signInWithOtp`.
  static String _toE164(String phone) =>
      phone.startsWith('+') ? phone : '+$phone';

  @override
  Future<void> attachPhone(String localPhone) async {
    await _client.auth.updateUser(
      UserAttributes(phone: _toInternational(localPhone)),
    );
  }

  @override
  Future<void> verifyPhoneOtp({
    required String localPhone,
    required String otp,
  }) async {
    await _client.auth.verifyOTP(
      type: OtpType.phoneChange,
      phone: _toInternational(localPhone),
      token: otp,
    );
  }

  @override
  Future<void> resendPhoneOtp(String localPhone) async {
    await _client.auth.resend(
      type: OtpType.phoneChange,
      phone: _toInternational(localPhone),
    );
  }

  @override
  Future<void> syncPhoneToProfile(String localPhone) async {
    // مزامنة الرقم أصبحت مسؤولية الخادم: مُشغِّل sync_phone_number_from_auth
    // يحدّث profiles.phone_number بعد تأكيد auth.users.phone. لا نكتب مباشرة من
    // العميل لأن الكتابة المباشرة يحظرها الحارس profiles_phone_requires_verified.
  }

  @override
  Future<String?> resolveEmail(String identifier) async {
    final value = identifier.trim();
    if (value.isEmpty) return null;

    // إيميل → نستخدمه مباشرة (مقصوص الأطراف ومنزوع الحروف الكبيرة).
    if (value.contains('@')) return value.toLowerCase();

    // رقم هاتف محلي → استعلام RPC عن الإيميل المرتبط به.
    final sanitized = PhoneUtils.normalize(value);
    try {
      final response = await _client.rpc(
        'get_email_by_phone',
        params: {'p_phone': sanitized},
      );
      final email = response as String?;
      if (email == null || email.isEmpty) return null;
      return email;
    } catch (e) {
      // لا نبتلع أخطاء الشبكة/الخادم الحقيقية خلف رسالة "لا يوجد حساب" عامة.
      rethrow;
    }
  }

  @override
  Future<bool> isPhoneAvailable(String localPhone) async {
    final sanitized = PhoneUtils.normalize(localPhone);
    final response = await _client.rpc(
      'is_phone_available',
      params: buildIsPhoneAvailableParams(phone: sanitized),
    );
    return response as bool;
  }

  @override
  Future<bool> isNationalIdAvailable(String nationalId) async {
    final normalized = NationalIdUtils.normalize(nationalId.trim());
    final response = await _client.rpc(
      'is_national_id_available',
      params: buildNationalIdAvailabilityParams(nationalId: normalized),
    );
    return response as bool;
  }

  @override
  Future<bool> isSignupPhoneAvailable(String localPhone) async {
    final sanitized = PhoneUtils.normalize(localPhone);
    final response = await _client.rpc(
      'is_signup_phone_available',
      params: buildSignupPhoneAvailabilityParams(phone: sanitized),
    );
    return response as bool;
  }

  @override
  Future<void> setNewPassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<void> requestForgotPasswordOtp(String localPhone) async {
    await _client.auth.signInWithOtp(
      phone: _toInternational(localPhone),
      shouldCreateUser: false,
    );
  }

  @override
  Future<void> verifyForgotPasswordOtp({
    required String localPhone,
    required String otp,
  }) async {
    await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: _toInternational(localPhone),
      token: otp,
    );
  }

  @override
  Future<void> resendForgotPasswordOtp(String localPhone) async {
    await _client.auth.resend(
      type: OtpType.sms,
      phone: _toInternational(localPhone),
    );
  }

  @override
  Future<void> requestLoginOtp(String localPhone) async {
    // `shouldCreateUser: false`: الدخول بالرمز للحسابات القائمة فقط — لا
    // يُنشئ GoTrue حسابًا جديدًا لرقم مجهول.
    await _client.auth.signInWithOtp(
      phone: _toInternational(localPhone),
      shouldCreateUser: false,
    );
  }

  @override
  Future<void> verifyLoginOtp({
    required String localPhone,
    required String otp,
  }) async {
    await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: _toInternational(localPhone),
      token: otp,
    );
  }

  @override
  Future<void> resendLoginOtp(String localPhone) async {
    await _client.auth.resend(
      type: OtpType.sms,
      phone: _toInternational(localPhone),
    );
  }

  @override
  Future<String?> getUserName() async {
    if (currentUser == null) return null;

    final response = await _client
        .from('profiles')
        .select('full_name')
        .eq('id', currentUser!.id)
        .maybeSingle();

    final name = response?['full_name'] as String?;
    if (name != null && name.isNotEmpty) return name;

    return currentUser!.userMetadata?['full_name'] as String?;
  }

  @override
  Future<void> requestAccountOtp() async {
    final phone = _client.auth.currentUser?.phone;
    if (phone == null || phone.isEmpty) {
      throw const DeleteAccountException('PHONE_REQUIRED');
    }
    // `shouldCreateUser: false`: رقم الحساب الحالي فقط، ولا يُنشأ حساب جديد.
    await _client.auth.signInWithOtp(
      phone: _toE164(phone),
      shouldCreateUser: false,
    );
  }

  @override
  Future<void> freezeAccount({
    required String otp,
    String? reasonCode,
    String? reasonText,
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) throw const DeleteAccountException('NO_SESSION');

    try {
      await _client.functions.invoke(
        'freeze-account',
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
        body: buildAccountExitBody(
          otp: otp,
          reasonCode: reasonCode,
          reasonText: reasonText,
        ),
      );
    } on FunctionException catch (e) {
      throw DeleteAccountException(deleteAccountErrorCode(e));
    }

    // الحساب تجمّد فعليًا على الخادم — نغلق الجلسة محليًا فلا يبقى داخله.
    // لا نمسح [LastAccountStore] عن قصد: تلميح «العودة إلى حسابك» يبقى صالحًا
    // لأن التجميد مؤقت وقابل للعكس.
    await _client.auth.signOut();
  }

  @override
  Future<void> deleteAccount({
    required String otp,
    String? reasonCode,
    String? reasonText,
  }) async {
    final session = _client.auth.currentSession;
    if (session == null) throw const DeleteAccountException('NO_SESSION');

    // `functions.invoke` يرمي FunctionsHttpException — وهي تمتدّ
    // [FunctionException] — عند أي رد غير 2xx، حاملةً جسم الاستجابة في
    // `details`. نستخرج منه رمز الخطأ (OTP_REQUIRED / INVALID_OTP) للتمييز في
    // الواجهة بدل انتظار رد ناجح بجسم خطأ.
    try {
      await _client.functions.invoke(
        'delete-account',
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
        body: buildAccountExitBody(
          otp: otp,
          reasonCode: reasonCode,
          reasonText: reasonText,
        ),
      );
    } on FunctionException catch (e) {
      throw DeleteAccountException(deleteAccountErrorCode(e));
    }

    await _client.auth.signOut();
    // الحساب حُذف نهائيًا — لا معنى لتلميح «العودة إلى حسابك» بعد الآن.
    await LastAccountStore().clear();
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final email = _client.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      throw const ChangePasswordNoEmailException();
    }

    // عميل معزول مؤقت للتحقق من كلمة المرور الحالية: بلا تفعيل التحديث
    // التلقائي وبلا تمرير مخزن (لا كتابة على القرص)، فلا تُلمس الجلسة
    // الرئيسية. يُسحب دخوله محليًا ويُغلق في finally على كل المسارات.
    final verifier = SupabaseClient(
      AppConfig.supabaseUrl,
      AppConfig.supabaseAnonKey,
      headers: {
        if (DeviceKey.instance.value != null)
          'x-device-key': DeviceKey.instance.value!,
      },
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    try {
      // نترك الاستثناء يمرّ كما هو (بلا توحيد): كلمة المرور الخاطئة تعود
      // `invalid_credentials`، وتجاوز الحد `over_request_rate_limit` (429)،
      // وفشل الشبكة AuthRetryableFetchException — ويميّزها
      // mapChangePasswordError في الواجهة، فلا نُقحم كل 4xx في «كلمة المرور
      // غير صحيحة».
      await verifier.auth.signInWithPassword(
        email: email,
        password: currentPassword,
      );

      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } finally {
      try {
        await verifier.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        // تنظيف أفضل جهد — لا يُخفي نتيجة العملية الحقيقية.
      }
      verifier.dispose();
    }
  }
}

/// الدور الحقيقي للمستخدم المسجّل من `profiles.role` (المصدر الموثوق) بلا بناء
/// `AuthCubit` — كان `PushNotificationService` يبني cubitًا رميًا لكل نداء
/// فيسجّل اشتراكًا في تدفق المصادقة لا يُلغى أبدًا (تسريب مستمعين). نفس منطق
/// `AuthCubit.resolveCurrentRole` بالضبط. تُرجع null عند غياب مستخدم مسجّل أو
/// تعذّر تحديد الدور من الخادم.
Future<String?> resolveCurrentUserRole(AuthService service) async {
  if (service.currentUser == null) return null;
  return service.getServerRole();
}

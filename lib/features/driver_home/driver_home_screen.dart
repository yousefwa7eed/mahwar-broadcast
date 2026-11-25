import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/auth/logout_coordinator.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/notification_model.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/location_service.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/widgets/account_exit_flow.dart';
import '../../core/auth/auth_service.dart';
import '../../l10n/app_localizations.dart';
import '../provider_home/provider_heartbeat.dart';
import 'driver_home_data.dart';
import 'widgets/driver_join_card.dart';
import 'widgets/driver_org_card.dart';
import 'widgets/driver_pending_card.dart';

/// رئيسية السائق: ثلاث حالات حصرية —
///  بلا مؤسسة → إدخال كود الانضمام،
///  طلب معلّق → انتظار الموافقة أو الإلغاء،
///  عضو مؤسسة → المؤسسة والوحدة والتوفّر وهوية QR.
///
/// النبضة (`driver_unit_heartbeat`) هي المسار الوحيد لكتابة الموقع/التوفّر؛
/// لا كتابة مباشرة على `provider_units` من العميل (الجدول مغلق بـ RLS).
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen>
    with WidgetsBindingObserver {
  final SupabaseClient _client = Supabase.instance.client;

  late final ProviderHeartbeat _heartbeat;

  /// إشعارات العضوية تُغيّر حالة الشاشة (قبول/رفض/إسناد/إزالة) — نعيد الجلب
  /// فور وصولها بدل انتظار السحب للتحديث.
  StreamSubscription<NotificationModel>? _orgNotifs;

  static const Set<String> _orgNotificationTypes = {
    'join_request',
    'join_approved',
    'join_rejected',
    'unit_assigned',
    'removed_from_org',
    'driver_left',
  };

  DriverHomeData? _data;
  bool _loading = true;
  bool _failed = false;
  bool _togglingOnline = false;
  bool _foreground = true;

  String? get _driverId => _client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _heartbeat = ProviderHeartbeat(sendBeat: _sendHeartbeat);
    _load();
    _orgNotifs = context
        .read<NotificationCubit>()
        .incoming
        .where((n) => _orgNotificationTypes.contains(n.type))
        .listen((_) => unawaited(_load(silent: true)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _orgNotifs?.cancel();
    _heartbeat.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    _foreground = foreground;
    _heartbeat.setForeground(foreground);
    if (foreground) unawaited(_load(silent: true));
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final raw = await _client.rpc('get_my_driver_home');
      if (!mounted) return;
      final data = raw is Map<String, dynamic>
          ? DriverHomeData.fromJson(raw)
          : null;
      if (data == null) throw StateError('unexpected driver home payload');
      setState(() {
        _data = data;
        _loading = false;
        _failed = false;
      });
      final online =
          data.inOrg && data.unit!.isActive && data.unit!.isOnline;
      _heartbeat
        ..setForeground(_foreground)
        ..setOnline(online);
    } catch (e) {
      if (!mounted) return;
      debugPrint('[DriverHome] load failed: $e');
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _sendHeartbeat() async {
    try {
      final data = _data;
      if (data == null || !data.inOrg || !data.unit!.isActive) return;
      final position = await LocationService.instance.getCurrentPosition(
        forceRefresh: true,
      );
      if (position == null) return;
      await _client.rpc(
        'driver_unit_heartbeat',
        params: {
          'p_latitude': position.latitude,
          'p_longitude': position.longitude,
          'p_accuracy': position.accuracy,
          'p_online': true,
        },
      );
    } catch (_) {
      // صمت تام: فشل النبضة لا يُسقِط الواجهة ولا يتآمر على نقطة الموقع.
      assert(() {
        debugPrint('driver_unit_heartbeat: skipped (network/permission)');
        return true;
      }());
    }
  }

  Future<void> _toggleOnline(bool value) async {
    final l10n = AppLocalizations.of(context);
    if (_togglingOnline) return;
    setState(() => _togglingOnline = true);
    try {
      final params = <String, dynamic>{'p_online': value};
      if (value) {
        final position = await LocationService.instance.getCurrentPosition(
          forceRefresh: true,
        );
        if (position != null) {
          params['p_latitude'] = position.latitude;
          params['p_longitude'] = position.longitude;
          params['p_accuracy'] = position.accuracy;
        }
      }
      await _client.rpc('driver_unit_heartbeat', params: params);
      if (!mounted) return;
      _heartbeat.setOnline(value);
      setState(() => _togglingOnline = false);
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _togglingOnline = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// تدفق «إدارة الحساب» (تجميد/حذف) — يُستدعى من ورقة الإعدادات.
  Future<void> _openAccountExit() async {
    final outcome = await showAccountExitFlow(
      context,
      authService: SupabaseAuthService(),
    );
    if (!mounted || outcome == null) return;
    if (outcome == AccountExitOutcome.frozen) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.freezeDone ??
            'تم تجميد حسابك — نورّيك في أي وقت',
      );
    }
    context.go('/select-user-type');
  }

  Future<void> _openSettings() async {    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: AppColors.error),
              title: Text(
                l10n?.logout ?? 'تسجيل الخروج',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontWeight: FontWeight.bold,
                  color: AppColors.error,
                ),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                LogoutCoordinator().logout(
                  context: context,
                  resetProfile: () => context.read<ProfileCubit>().reset(),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.manage_accounts_outlined,
                color: AppColors.error,
              ),
              title: Text(
                l10n?.accountExitTitle ?? 'إدارة الحساب',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  color: AppColors.error,
                ),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _openAccountExit();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isDark = settings.themeMode == ThemeMode.dark;
    final isArabic = settings.locale.languageCode == 'ar';
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        elevation: 0,
        title: Text(
          l10n?.driverHomeTitle ?? 'رئيسية السائق',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : const Color(0xFF1E1E1E),
          ),
        ),
        actions: [
          IconButton(
            tooltip: l10n?.driverRefresh ?? 'تحديث',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _load(),
          ),
          IconButton(
            tooltip: l10n?.driverSettings ?? 'إعدادات الحساب',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(isDark, isArabic, l10n)),
    );
  }

  Widget _buildBody(
    bool isDark,
    bool isArabic,
    AppLocalizations? l10n,
  ) {
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: [
          if ((_data?.fullName ?? '').isNotEmpty) ...[
            Text(
              _data!.fullName,
              style: TextStyle(
                fontFamily: isArabic ? 'Zain' : 'Poppins',
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_failed)
            _buildErrorCard(isArabic, l10n, textSecondary)
          else if (_data != null) ..._buildStateSection(isDark, isArabic),
        ],
      ),
    );
  }

  List<Widget> _buildStateSection(bool isDark, bool isArabic) {
    final data = _data!;
    if (data.inOrg) {
      final driverId = _driverId ?? data.org!.id;
      return [
        DriverOrgCard(
          data: data,
          driverId: driverId,
          isDark: isDark,
          isOnline: data.unit!.isOnline,
          togglingOnline: _togglingOnline,
          onToggleOnline: _toggleOnline,
          onLeftOrg: () => _load(),
        ),
      ];
    }
    if (data.request != null) {
      return [
        DriverPendingCard(
          orgName: data.request!.workshopName,
          requestId: data.request!.id,
          isDark: isDark,
          onCancelled: () => _load(),
        ),
      ];
    }
    return [
      DriverJoinCard(isDark: isDark, onRequested: () => _load()),
    ];
  }

  Widget _buildErrorCard(
    bool isArabic,
    AppLocalizations? l10n,
    Color textSecondary,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.error, size: 34),
          const SizedBox(height: 10),
          Text(
            l10n?.driverLoadError ??
                'تعذّر تحميل بيانات حسابك. حاول التحديث مرة أخرى.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              height: 1.45,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => _load(),
            child: Text(
              l10n?.retry ?? 'إعادة المحاولة',
              style: TextStyle(
                fontFamily: isArabic ? 'Cairo' : 'Poppins',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

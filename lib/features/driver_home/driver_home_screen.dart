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
import '../../core/models/order.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/input_lock.dart';
import '../../core/services/location_service.dart';
import '../../core/services/server_clock.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/widgets/account_exit_flow.dart';
import '../../core/widgets/order_report_sheet.dart';
import '../../core/auth/auth_service.dart';
import '../../l10n/app_localizations.dart';
import '../provider_home/provider_heartbeat.dart';
import '../provider_home/provider_order_location_sharer.dart';
import '../provider_home/widgets/complete_order_sheet.dart';
import 'driver_home_data.dart';
import 'driver_orders_data.dart';
import 'widgets/driver_join_card.dart';
import 'widgets/driver_offer_card.dart';
import 'widgets/driver_orders_section.dart';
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

  /// إشعارات الطلبات تُغيّر مسار السواق (عرض جديد/تأكيد/إغلاق) — نعيد الجلب.
  static const Set<String> _orderNotificationTypes = {
    'order_offer',
    'order_confirmed',
    'order_rejected',
    'order_completed',
    'order_cancelled',
  };

  StreamSubscription<NotificationModel>? _orderNotifs;

  DriverHomeData? _data;
  List<DriverOffer> _offers = const [];
  DriverOrdersBundle _orders = DriverOrdersBundle.empty;
  bool _loading = true;
  bool _failed = false;
  bool _togglingOnline = false;
  bool _foreground = true;

  /// عرض جارٍ قبوله/رفضه — يُعطّل أزرار بطاقته وحدها.
  final Set<String> _busyOffers = {};
  bool _completing = false;

  /// كل 10 ثوانٍ نُسقط عرضاً انتهت دقيقتاه محلياً (الخادم يغلقها في الـcron)،
  /// فلا تقف بطاقة منتهية بأزرار لا تعمل.
  Timer? _expiryTimer;

  String? get _driverId => _client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _heartbeat = ProviderHeartbeat(sendBeat: _sendHeartbeat);
    unawaited(ServerClock.instance.refresh());
    _load();
    _orgNotifs = context
        .read<NotificationCubit>()
        .incoming
        .where((n) => _orgNotificationTypes.contains(n.type))
        .listen((_) => unawaited(_load(silent: true)));
    _orderNotifs = context
        .read<NotificationCubit>()
        .incoming
        .where((n) => _orderNotificationTypes.contains(n.type))
        .listen(_onOrderNotification);
    _expiryTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_offers.isEmpty || !mounted) return;
      final now = ServerClock.instance.now;
      final alive = _offers
          .where((o) => o.expiresAt == null || o.expiresAt!.isAfter(now))
          .toList(growable: false);
      if (alive.length != _offers.length) setState(() => _offers = alive);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _orgNotifs?.cancel();
    _orderNotifs?.cancel();
    _expiryTimer?.cancel();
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
      unawaited(_loadOrders());
    } catch (e) {
      if (!mounted) return;
      debugPrint('[DriverHome] load failed: $e');
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _onOrderNotification(NotificationModel n) {
    if (n.type == 'order_offer') {
      unawaited(
        SoundEffectsService.instance.play(
          SoundEffect.newOrder,
          dedupeKey: 'order_offer_${n.orderId ?? n.id}',
        ),
      );
    }
    unawaited(_load(silent: true));
  }

  /// العروض والطلبات مسار مستقل: فشله لا يُسقِط الشاشة، وغياب الدوال قبل
  /// تطبيق الترحيل يظهر كقائمتين فارغتين لا كخطأ.
  Future<void> _loadOrders() async {
    try {
      final results = await Future.wait([
        _client.rpc('get_my_order_offers'),
        _client.rpc('get_my_driver_orders'),
      ]);
      if (!mounted) return;
      final offersRaw = results[0];
      final ordersRaw = results[1];
      final offers = offersRaw is List
          ? offersRaw
                .whereType<Map<String, dynamic>>()
                .map(DriverOffer.fromJson)
                .toList(growable: false)
          : const <DriverOffer>[];
      final bundle = ordersRaw is Map<String, dynamic>
          ? DriverOrdersBundle.fromJson(ordersRaw)
          : DriverOrdersBundle.empty;
      setState(() {
        _offers = offers;
        _orders = bundle;
      });
      _syncLocationSharing(bundle);
    } catch (e) {
      debugPrint('[DriverHome] orders load failed: $e');
    }
  }

  /// يبثّ موقع السواق طالما هناك طلب confirmed نشط — الخادم يرفض موقعاً قديماً
  /// عند طلب الإغلاق، فالبثّ شرط إتمام لا رفاهية.
  void _syncLocationSharing(DriverOrdersBundle bundle) {
    for (final item in bundle.active) {
      if (item.order.status == OrderStatus.confirmed) {
        ProviderOrderLocationSharer.instance.ensureSharing(item.order.id);
        return;
      }
    }
    ProviderOrderLocationSharer.instance.stop();
  }

  Future<void> _acceptOffer(
    DriverOffer offer, {
    double? price,
    int? etaMinutes,
  }) async {
    if (_busyOffers.contains(offer.offerId)) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busyOffers.add(offer.offerId));
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'accept_order_offer',
          params: {
            'p_offer_id': offer.offerId,
            'p_price': ?price,
            'p_eta_minutes': ?etaMinutes,
          },
        ),
      );
      if (!mounted) return;
      setState(
        () => _offers = _offers
            .where((o) => o.offerId != offer.offerId)
            .toList(growable: false),
      );
      AppMessenger.showSuccessToast(
        context,
        l10n?.driverOfferAcceptedToast ??
            'تم قبول الطلب — بانتظار تأكيد العميل.',
      );
      unawaited(_load(silent: true));
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
      // قد يكون العرض انتهى/أُسند لغيره — نعيد القائمتين لحالتهما الحقيقية.
      unawaited(_loadOrders());
    } finally {
      if (mounted) setState(() => _busyOffers.remove(offer.offerId));
    }
  }

  Future<void> _rejectOffer(DriverOffer offer, String reason) async {
    if (_busyOffers.contains(offer.offerId)) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busyOffers.add(offer.offerId));
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'reject_order_offer',
          params: {
            'p_offer_id': offer.offerId,
            if (reason.isNotEmpty) 'p_reason': reason,
          },
        ),
      );
      if (!mounted) return;
      setState(
        () => _offers = _offers
            .where((o) => o.offerId != offer.offerId)
            .toList(growable: false),
      );
      AppMessenger.showToast(
        context,
        l10n?.driverOfferRejectedToast ?? 'تم رفض الطلب.',
      );
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) {
        setState(() => _busyOffers.remove(offer.offerId));
        unawaited(_loadOrders());
      }
    }
  }

  Future<void> _completeOrder(DriverOrderItem item) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showCompleteOrderSheet(context);
    if (choice == null || !mounted) return;

    if (choice == CompleteOrderChoice.reportProblem) {
      await showOrderReportSheet(context, orderId: item.order.id);
      if (mounted) unawaited(_loadOrders());
      return;
    }

    setState(() => _completing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'provider_complete_order',
          params: {'p_order_id': item.order.id},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          item.order.id,
          OrderStatus.awaitingCompletion,
          forProvider: true,
        ),
      );
      if (!mounted) return;
      AppMessenger.showSuccessToast(
        context,
        l10n?.providerCompletionRequestedToast ??
            'اتبع العميل لحد ما يأكّد الإغلاق — العملية بتتحسبلك بعد الإغلاق',
      );
      unawaited(_loadOrders());
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _completing = false);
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
      // معرّف المستخدم الحقيقي فقط — لا سقوط إلى معرّف المؤسسة في QR الهوية.
      final driverId = _driverId;
      return [
        // العروض أولاً: نافذتها دقيقتان — قرار الآن قبل أي شيء آخر.
        for (final offer in _offers) ...[
          DriverOfferCard(
            key: ValueKey(offer.offerId),
            offer: offer,
            isDark: isDark,
            busy: _busyOffers.contains(offer.offerId),
            onAccept: ({double? price, int? etaMinutes}) =>
                _acceptOffer(offer, price: price, etaMinutes: etaMinutes),
            onReject: (reason) => _rejectOffer(offer, reason),
          ),
          const SizedBox(height: 12),
        ],
        DriverOrgCard(
          data: data,
          driverId: driverId,
          isDark: isDark,
          isOnline: data.unit!.isOnline,
          togglingOnline: _togglingOnline,
          onToggleOnline: _toggleOnline,
          onLeftOrg: () => _load(),
        ),
        const SizedBox(height: 18),
        DriverOrdersSection(
          bundle: _orders,
          isDark: isDark,
          completing: _completing,
          onComplete: _completeOrder,
          onLocationTap: (item) =>
              context.push('/request/map?orderId=${item.order.id}'),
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

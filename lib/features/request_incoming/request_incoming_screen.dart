import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/models/order.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/location_service.dart';
import '../../core/services/native_alarm_bridge.dart';
import '../../core/services/order_alarm_ack.dart';
import '../../core/services/order_alarm_service.dart';
import '../../core/services/service_type_directory.dart';
import '../../l10n/app_localizations.dart';

/// نافذة المنبّه الواردة للمزوّد — بنمط شاشة المكالمة: تفتح من الإشعار
/// أو من full-screen intent فوق أي شاشة (وأعلى شاشة القفل)، تعرض الخدمة
/// ونوع العربية، ولها زرّان: «تفاصيل الطلب» (يُسكت المنبّه ويفتح السعر)
/// و«إغلاق المنبه» (يُسكت ويعيد النافذة هادئة — الطلب ما زال ينتظر).
///
/// الرنين نفسه في الخدمة الأصلية على أندرويد؛ إغلاق الشاشة بالرجوع لا يوقفه
/// — يعيده الخادم مع كل دفع حتى يفتح المزوّد التفاصيل أو تنتهي المهلة (5د).
class RequestIncomingScreen extends StatefulWidget {
  final String orderId;

  const RequestIncomingScreen({super.key, required this.orderId});

  @override
  State<RequestIncomingScreen> createState() => _RequestIncomingScreenState();
}

class _RequestIncomingScreenState extends State<RequestIncomingScreen>
    with SingleTickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;

  Order? _order;
  String _serviceName = '';
  String _address = '';
  bool _isLoading = true;
  String? _error;
  bool _leftBecauseInactive = false;
  bool _muted = false;

  RealtimeChannel? _orderChannel;
  Timer? _hapticTimer;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    // الرنين مصدره OrderAlarmService (خدمة أصلية على أندرويد)؛ الشاشة تضمن
    // أنه قائم وتضيف نبض اهتزاز دوري يواكب الصوت، وتُظهر نفسها فوق القفل.
    unawaited(OrderAlarmService.instance.ensureIncomingRinging(widget.orderId));
    unawaited(NativeAlarmBridge.instance.setShowOnLock(true));
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
      lowerBound: 0.92,
      upperBound: 1.06,
    )..repeat(reverse: true);
    _hapticTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
    });
    _load();
    _loadMutedState();
    _subscribeToOrderChanges();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _hapticTimer?.cancel();
    _orderChannel?.unsubscribe();
    unawaited(NativeAlarmBridge.instance.setShowOnLock(false));
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final row = await _client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .single();
      final order = Order.fromJson(row);
      await ServiceTypeDirectory.instance.ensureLoaded();
      if (!mounted) return;
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      final serviceName = ServiceTypeDirectory.instance.nameFor(
            order.serviceTypeId,
            isArabic,
          ) ??
          order.serviceTypeId;
      setState(() {
        _order = order;
        _serviceName = serviceName;
        _address = order.addressText ?? '';
        _isLoading = false;
      });
      if (order.status != OrderStatus.pending) {
        _leaveBecauseInactive();
        return;
      }
      unawaited(_resolveAddress(order));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppLocalizations.of(context)?.orderLoadFailed ??
            'تعذّر تحميل بيانات الطلب';
        _isLoading = false;
      });
    }
  }

  Future<void> _resolveAddress(Order order) async {
    if (_address.trim().isNotEmpty) return;
    try {
      final localeId = Localizations.localeOf(context).languageCode;
      final address = await LocationService.instance.getAddressForLocation(
        order.latitude,
        order.longitude,
        localeId: localeId,
      );
      if (mounted && address.isNotEmpty) {
        setState(() => _address = address);
      }
    } catch (_) {
      // بلا جيوكودينغ يبقى نص «الموقع على الخريطة» — التفاصيل الكاملة في
      // شاشة الطلب.
    }
  }

  void _subscribeToOrderChanges() {
    _orderChannel = _client
        .channel('incoming-alarm-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.orderId,
          ),
          callback: (payload) {
            if (_leftBecauseInactive) return;
            final status = Order.tryParseStatus(
              (payload.newRecord['status'] as String?) ?? '',
            );
            if (status == null || status == OrderStatus.pending) return;
            _leaveBecauseInactive();
          },
        )
        .subscribe();
  }

  /// الطلب لم يعد بانتظار عرض سعر (أُلغي/انتهت المهلة/رُدّ من جهاز آخر):
  /// نوقف الرنين ونخرج برسالة واحدة إلى لوحة المزوّد.
  void _leaveBecauseInactive() {
    if (_leftBecauseInactive || !mounted) return;
    _leftBecauseInactive = true;
    unawaited(OrderAlarmService.instance.cancelNewOrder(widget.orderId));
    // الطلب انتهى: لا معنى لكتمه بعد اليوم — نمسح المفتاح.
    unawaited(clearAlarmMuted(widget.orderId));
    AppMessenger.showToast(
      context,
      AppLocalizations.of(context)?.orderNoLongerAvailable ??
          'عذراً، هذا الطلب لم يعد متاحاً (ربما انتهت مدته)',
      background: AppColors.warning,
    );
    context.go('/home/provider');
  }

  void _openDetails() {
    // شاشة السعر تُسكِت الصفارة عند فتحها (openDecisionScreen) — هذا هو
    // «إقرار» المنبّه الوحيد، ويمسح كتم «إغلاق المنبه» أيضاً.
    context.pushReplacement('/request/quote?orderId=${widget.orderId}');
  }

  /// «إغلاق المنبه": يوقف الرنين فوراً ويُكتم الطلب حتى تفتح تفاصيله —
  /// الخادم يعيد الدفع كل دقيقة، والكتم يمنع عودة الصوت مع كل دفعة.
  void _closeAlarm() {
    if (_muted) return;
    _applyMuted();
    setState(() => _muted = true);
    unawaited(OrderAlarmService.instance.muteNewOrder(widget.orderId));
  }

  void _applyMuted() {
    _hapticTimer?.cancel();
    _pulse.stop();
  }

  Future<void> _loadMutedState() async {
    final muted = await isAlarmMuted(widget.orderId);
    if (!mounted || !muted || _muted) return;
    _applyMuted();
    setState(() => _muted = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A1A1E), Color(0xFF2B2118), Color(0xFF121212)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              children: [
                Text(
                  l10n?.incomingOrderScreenTitle ?? 'محور | طلب جديد',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    color: Colors.white54,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                _buildPulse(),
                const SizedBox(height: 28),
                Text(
                  l10n?.incomingOrderHeading ?? 'وصلك طلب قريب منك',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _muted
                      ? (l10n?.incomingOrderAlarmClosedHint ??
                          'المنبه اتقفل. الطلب لسه مستنيك — افتح تفاصيله لما تكون جاهز.')
                      : (l10n?.incomingOrderKeepRingingHint ??
                          'المنبّه هيفضل رانّ لحد ما تفتح تفاصيل الطلب.'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    height: 1.7,
                    color: Colors.white70,
                  ),
                ),
                if (_carTypeLine.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppColors.orangePrimary.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      _carTypeLine,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.orangeLight,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 28),
                Expanded(child: _buildDetailsCard(l10n)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// نوع العربية كما طلبه المزوّد: يظهر بخط بارز تحت العنوان (ماركة/موديل/
  /// سنة) قبل أي تفاصيل، بلا لوحة — اللوحة تبقى داخل البطاقة.
  String get _carTypeLine {
    final order = _order;
    if (order == null) return '';
    return [order.carMake, order.carModel, '${order.carYear}']
        .where((part) => part.trim().isNotEmpty)
        .join(' ');
  }

  Widget _buildPulse() {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) =>
          Transform.scale(scale: _pulse.value, child: child),
      child: Container(
        width: 108,
        height: 108,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.orangePrimary.withValues(alpha: 0.16),
          border: Border.all(
            color: AppColors.orangePrimary.withValues(alpha: 0.55),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.orangePrimary.withValues(alpha: 0.35),
              blurRadius: 32,
              spreadRadius: 4,
            ),
          ],
        ),
        child: const Icon(
          Icons.notifications_active_rounded,
          size: 52,
          color: AppColors.orangePrimary,
        ),
      ),
    );
  }

  Widget _buildDetailsCard(AppLocalizations? l10n) {
    // الزرّان يظهران دائماً — حتى لو تعذّر تحميل بيانات الطلب (شبكة/سباق)،
    // فيبقى بإمكان المزوّد فتح التفاصيل أو إسكات المنبّه.
    final Widget content;
    if (_isLoading) {
      content = const Center(
        child: CircularProgressIndicator(color: AppColors.orangePrimary),
      );
    } else if (_error != null || _order == null) {
      content = Center(
        child: Text(
          _error ?? '',
          textAlign: TextAlign.center,
          style: const TextStyle(fontFamily: 'Cairo', color: Colors.white70),
        ),
      );
    } else {
      content = _buildOrderInfo(l10n, _order!);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: content),
          const SizedBox(height: 20),
          _buildActions(l10n),
        ],
      ),
    );
  }

  Widget _buildOrderInfo(AppLocalizations? l10n, Order order) {
    final carLine = [
      order.carMake,
      order.carModel,
      '${order.carYear}',
      if (order.carPlate != null && order.carPlate!.trim().isNotEmpty)
        order.carPlate!,
    ].where((part) => part.trim().isNotEmpty).join(' • ');

    final addressText = _address.trim().isNotEmpty
        ? _address
        : (l10n?.incomingOrderMapFallback ??
            'الموقع على الخريطة — التفاصيل الكاملة في الطلب');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDetailRow(
          icon: Icons.build_circle_outlined,
          label: l10n?.incomingOrderServiceLabel ?? 'الخدمة',
          value: _serviceName,
        ),
        const SizedBox(height: 16),
        _buildDetailRow(
          icon: Icons.directions_car_filled_outlined,
          label: l10n?.incomingOrderCarLabel ?? 'العربية',
          value: carLine,
        ),
        const SizedBox(height: 16),
        _buildDetailRow(
          icon: Icons.location_on_outlined,
          label: l10n?.incomingOrderAddressLabel ?? 'الموقع',
          value: addressText,
        ),
        if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildDetailRow(
            icon: Icons.notes_rounded,
            label: l10n?.incomingOrderNotesLabel ?? 'وصف العطل',
            value: order.notes!.trim(),
          ),
        ],
        const Spacer(),
      ],
    );
  }

  Widget _buildActions(AppLocalizations? l10n) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _openDetails,
              icon: const Icon(Icons.assignment_outlined, size: 22),
              label: Text(
                l10n?.incomingOrderOpenDetails ?? 'تفاصيل الطلب',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
        if (!_muted) ...[
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 54,
              child: OutlinedButton(
                onPressed: _closeAlarm,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.35),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  l10n?.incomingOrderCloseAlarm ?? 'إغلاق المنبه',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.orangeLight),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: Colors.white54,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

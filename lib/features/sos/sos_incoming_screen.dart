import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/order.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/order_alarm_service.dart';
import '../../core/utils/distance_format.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../l10n/app_localizations.dart';
import 'sos_api.dart';
import 'sos_params.dart';

/// شاشة المزوّد لنداء نجدة وارد.
///
/// تفتح تلقائياً من الإشعار أو من بطاقة النداء في الرئيسية، وتُرنّ بنغمة
/// النظام مع اهتزاز متكرر حتى يقبل المزوّد أو يرفض — لا تعتمد على صوت مخصّص.
/// بعد القبول يظهر رقم العميل (عبر `get_order_contact` وحدها) ويُفتح المسار.
class SosIncomingScreen extends StatefulWidget {
  final String orderId;

  const SosIncomingScreen({super.key, required this.orderId});

  @override
  State<SosIncomingScreen> createState() => _SosIncomingScreenState();
}

class _SosIncomingScreenState extends State<SosIncomingScreen>
    with WidgetsBindingObserver {
  static const Duration _pollInterval = Duration(seconds: 3);
  static const Duration _alarmInterval = Duration(milliseconds: 2500);

  final SupabaseClient _client = Supabase.instance.client;
  late final SosApi _api = SosApi(_client);

  Order? _order;
  SosProviderInfo? _provider;
  int _secondsLeft = sosWindowSeconds;
  String? _ownerPhone;
  int _etaMinutes = 15;
  bool _isLoading = true;
  bool _isBusy = false;
  bool _isAccepted = false;
  String? _errorMessage;
  bool _isAlarming = false;

  Timer? _poller;
  Timer? _countdown;
  Timer? _alarm;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // شاشة النداء ظهرت للمزوّد — نسجّل ذلك فقط، والرنين يستمر فوقها حتى يردّ.
    OrderAlarmService.instance.openSosDecisionScreen(widget.orderId);
    unawaited(_refresh(initial: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimers();
    OrderAlarmService.instance.closeSosDecisionScreen(widget.orderId);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الصوت والاهتزاز في المقدمة فقط: الإشعار النظامي يغطي الخلفية.
    if (state == AppLifecycleState.resumed) {
      unawaited(_refresh());
    } else {
      _stopAlarm();
    }
  }

  void _stopTimers() {
    _poller?.cancel();
    _poller = null;
    _countdown?.cancel();
    _countdown = null;
    _stopAlarm();
  }

  void _stopAlarm() {
    _alarm?.cancel();
    _alarm = null;
    _isAlarming = false;
  }

  void _startAlarm() {
    if (_isAlarming) return;
    _isAlarming = true;
    unawaited(_alarmPulse());
    _alarm = Timer.periodic(_alarmInterval, (_) => unawaited(_alarmPulse()));
    // نغمة النظام المحلية نقطة واحدة عند كل نبضة؛ إشعار قناة النجدة هو الصوت
    // المتكرر الحقيقي (يعيد نفسه من الخدمة حتى الرد).
    unawaited(OrderAlarmService.instance.ringSos(
      orderId: widget.orderId,
      title: null,
      body: null,
    ));
  }

  Future<void> _alarmPulse() async {
    if (!mounted || !_isAlarming) return;
    try {
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}
    try {
      await HapticFeedback.heavyImpact();
    } catch (_) {}
  }

  Future<void> _refresh({bool initial = false}) async {
    try {
      final snapshot = await _api.status(widget.orderId);
      if (!mounted) return;

      final order = snapshot.order;
      final dispatch = snapshot.dispatch;
      setState(() {
        _order = order;
        _provider = snapshot.provider;
        _secondsLeft = (dispatch?.secondsLeft ?? 0).clamp(0, sosWindowSeconds);
        _isLoading = false;
        if (order.status == OrderStatus.confirmed && order.providerId != null) {
          _isAccepted = true;
        }
      });

      if (_isAccepted) {
        _stopTimers();
        unawaited(OrderAlarmService.instance.cancelSos(widget.orderId));
        await _loadOwnerPhone();
        return;
      }

      final offerAlive = order.status == OrderStatus.pending &&
          _secondsLeft > 0 &&
          dispatch?.outcome == 'pending';
      if (offerAlive) {
        _startAlarm();
        _startPolling();
      } else {
        _stopTimers();
        unawaited(OrderAlarmService.instance.cancelSos(widget.orderId));
      }
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isLoading = false;
        _errorMessage = RpcErrorTranslator.translate(e, l10n);
      });
      if (initial) _stopTimers();
    }
  }

  void _startPolling() {
    _poller ??= Timer.periodic(_pollInterval, (_) => unawaited(_refresh()));
    _countdown ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft -= 1);
      }
      // عند الصفر يكفي أن يستطلع الخادم الحالة؛ النافذة ستُغلق هناك رسمياً.
      if (_secondsLeft <= 0) _stopAlarm();
    });
  }

  Future<void> _loadOwnerPhone() async {
    if (_ownerPhone != null) return;
    try {
      final phone = await _api.ownerContact(widget.orderId);
      if (!mounted) return;
      setState(() => _ownerPhone = phone);
    } catch (_) {
      // يبقى الرقم غير معروض؛ زر الاتصال يظهر حين يصل في تحديث لاحق.
    }
  }

  Future<void> _accept() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      await _api.accept(widget.orderId, etaMinutes: _etaMinutes);
      if (!mounted) return;
      _stopAlarm();
      unawaited(OrderAlarmService.instance.cancelSos(widget.orderId));
      setState(() => _isAccepted = true);
      await _loadOwnerPhone();
      if (!mounted) return;
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isBusy = false;
        _errorMessage = RpcErrorTranslator.translate(e, l10n);
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _decline() async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.sosIncomingDecline ?? 'رفض',
      message: l10n?.sosCancelBody ?? 'سيتوقف البحث عن مزوّد الآن.',
      confirmLabel: l10n?.sosIncomingDecline ?? 'رفض',
      cancelLabel: l10n?.sosCancelKeep ?? 'استمرار البحث',
    );
    if (!confirmed) return;
    setState(() => _isBusy = true);
    try {
      await _api.decline(widget.orderId);
      if (!mounted) return;
      _stopTimers();
      unawaited(OrderAlarmService.instance.cancelSos(widget.orderId));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
        background: AppColors.error,
      );
    }
  }

  /// انسحاب بعد القبول — مسموح، ويُنبَّه العميل برسالة واضحة.
  Future<void> _withdraw() async {
    if (_isBusy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.notificationTitleSosProviderWithdrew ?? 'انسحب المزوّد',
      message: l10n?.notificationBodySosProviderWithdrew ??
          'اعتذر المزوّد عن طلب النجدة. جرّب مزوّداً آخر أو اتصل بالأرقام المقترحة.',
      confirmLabel: l10n?.sosIncomingDecline ?? 'رفض',
      cancelLabel: l10n?.sosBack ?? 'رجوع',
    );
    if (!confirmed) return;
    setState(() => _isBusy = true);
    try {
      await _api.withdraw(widget.orderId);
      if (!mounted) return;
      unawaited(OrderAlarmService.instance.cancelSos(widget.orderId));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
        background: AppColors.error,
      );
    }
  }

  Future<void> _callOwner() async {
    final phone = _ownerPhone;
    if (phone == null) return;
    try {
      await launchUrl(
        Uri.parse('tel:$phone'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.sosCallFailed ??
            'تعذّر فتح تطبيق الاتصال',
        background: AppColors.error,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // البناء
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          l10n?.sosIncomingTitle ?? 'نداء نجدة فوري',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(child: _buildBody(isDark, l10n)),
    );
  }

  Widget _buildBody(bool isDark, AppLocalizations? l10n) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.orangePrimary),
      );
    }

    if (_isAccepted) return _buildAccepted(isDark, l10n);

    final order = _order;
    final offerExpired = order == null ||
        order.status != OrderStatus.pending ||
        _secondsLeft <= 0;

    if (offerExpired) return _buildExpired(isDark, l10n);

    return _buildOffer(isDark, l10n, order);
  }

  Widget _buildOffer(bool isDark, AppLocalizations? l10n, Order order) {
    final distance = formatApproxDistance(
      _provider?.distanceMeters,
      meterUnit: l10n?.m ?? 'م',
      kmUnit: l10n?.km ?? 'كم',
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Center(
          child: _AlarmBadge(active: _isAlarming),
        ),
        const SizedBox(height: 18),
        Text(
          l10n?.sosIncomingTitle ?? 'نداء نجدة فوري',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n?.sosIncomingDistance(distance) ?? '$distance عنك',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: AppColors.orangePrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          order.notes != null && order.notes!.trim().isNotEmpty
              ? (l10n?.sosIncomingProblem(order.notes!.trim()) ??
                  'المشكلة: ${order.notes!.trim()}')
              : (l10n?.sosIncomingNoProblem ??
                  'العميل في حاجة لنجدة فورية'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 14,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            l10n?.sosSearchingSeconds('$_secondsLeft') ??
                'متبقي $_secondsLeft ثانية',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n?.sosEtaChooseTitle ?? 'وقت الوصول المتوقع',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: sosEtaOptions.map((minutes) {
            final selected = _etaMinutes == minutes;
            return ChoiceChip(
              label: Text(
                l10n?.sosEtaChip('$minutes') ?? '$minutes دقيقة',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary),
                ),
              ),
              selected: selected,
              showCheckmark: false,
              selectedColor: AppColors.orangePrimary,
              backgroundColor:
                  isDark ? AppColors.darkCard : AppColors.lightCard,
              side: BorderSide(
                color: selected
                    ? AppColors.orangePrimary
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              onSelected: (_) => setState(() => _etaMinutes = minutes),
            );
          }).toList(growable: false),
        ),
        const SizedBox(height: 16),
        Text(
          l10n?.sosIncomingHint ??
              'بعد القبول يتاح لك رقم العميل، ويرى هو أنك في الطريق إليه.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            height: 1.5,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              color: AppColors.error,
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: _isBusy ? null : _accept,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              disabledBackgroundColor: AppColors.success.withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 0,
            ),
            child: _isBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    l10n?.sosIncomingAccept ?? 'قبول والتحرك فوراً',
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _isBusy ? null : _decline,
          child: Text(
            l10n?.sosIncomingDecline ?? 'رفض',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAccepted(bool isDark, AppLocalizations? l10n) {
    final order = _order;
    final phone = _ownerPhone;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              size: 44,
              color: AppColors.success,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          l10n?.sosIncomingAcceptedTitle ?? 'تم القبول — العميل في انتظارك',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 20),
        if (phone != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.call_rounded, color: AppColors.success),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.sosIncomingOwnerPhone ?? 'رقم العميل',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                      Text(
                        phone,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: _callOwner,
                  icon: const Icon(Icons.call_rounded, size: 16),
                  label: Text(
                    l10n?.sosCall ?? 'اتصال',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        if (order != null)
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => context.push('/request/map?orderId=${order.id}'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(
                Icons.navigation_rounded,
                size: 18,
                color: Colors.white,
              ),
              label: Text(
                l10n?.sosIncomingOpenMap ?? 'فتح المسار',
                style: const TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              l10n?.sosIncomingDone ?? 'تم',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: _isBusy ? null : _withdraw,
            child: Text(
              l10n?.notificationTitleSosProviderWithdrew ?? 'انسحب المزوّد',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: AppColors.error,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpired(bool isDark, AppLocalizations? l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.timer_off_rounded,
              size: 56,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ??
                  (l10n?.sosIncomingOfferExpired ?? 'انتهت مدة هذا العرض'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 15,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                l10n?.sosIncomingDone ?? 'تم',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// دائرة إنذار نابضة تُظهر أن النداء ما زال يرنّ.
class _AlarmBadge extends StatefulWidget {
  const _AlarmBadge({required this.active});

  final bool active;

  @override
  State<_AlarmBadge> createState() => _AlarmBadgeState();
}

class _AlarmBadgeState extends State<_AlarmBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _AlarmBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final scale = 1 + _controller.value * 0.06;
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: AppColors.orangePrimary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: const BoxDecoration(
                  color: AppColors.orangePrimary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.local_shipping_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

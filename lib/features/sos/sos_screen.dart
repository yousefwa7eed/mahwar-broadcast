import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/order.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/location_service.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../l10n/app_localizations.dart';
import '../request_tracking/widgets/sos_tracking_panel.dart';
import 'sos_api.dart';
import 'widgets/sos_guide_sheet.dart';
import '../../core/services/owner_location_sharer.dart';
import 'sos_params.dart';
import 'widgets/sos_fallback_list.dart';
import 'widgets/sos_provider_card.dart';

/// صفحة العميل لنداء النجدة الفورية (ونش).
///
/// المسار: موافقة صريحة على مشاركة الموقع والهاتف → تحديد موقع حديث → معاينة
/// المزوّد الذي اختاره الخادم → تأكيد نهائي → البحث (محاولتان × دقيقتان) →
/// قبول (طمأنينة + رقم المزوّد) أو فشل (أرقام أوناش مسجّلة).
///
/// كل الاختيار والتوزيع على الخادم؛ الشاشة تستطلع `sos_status` كل 3 ثوانٍ
/// وتعرض النتيجة فقط. بتمرير [orderId] تُستأنف متابعة نداء قائم بدل بدء جديد.
class SosScreen extends StatefulWidget {
  final String? orderId;

  const SosScreen({super.key, this.orderId});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

enum _SosStage { consent, locating, locationRequired, preview, searching, accepted, completed, failed }

class _SosScreenState extends State<SosScreen> with WidgetsBindingObserver {
  /// كل ثانية: نداء النجدة لا يحتمل حالة متأخرة — قبولٌ أو انسحابٌ يظهر فوراً.
  static const Duration _pollInterval = Duration(seconds: 1);

  final SupabaseClient _client = Supabase.instance.client;
  late final SosApi _api = SosApi(_client);

  _SosStage _stage = _SosStage.consent;
  SosPreview? _preview;
  SosStatusSnapshot? _snapshot;
  double? _latitude;
  double? _longitude;
  String? _addressText;
  String? _problemKey;
  String? _errorMessage;
  int _secondsLeft = sosWindowSeconds;
  bool _isBusy = false;

  Timer? _poller;
  Timer? _countdown;

  /// استكشاف المزوّدين المتاحين ومرحلة المعاينة مفتوحة (قبل إرسال النداء).
  Timer? _previewPoller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final orderId = widget.orderId;
    if (orderId != null && orderId.isNotEmpty) {
      _stage = _SosStage.searching;
      _isBusy = true;
      unawaited(_resume(orderId));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPolling();
    super.dispose();
  }

  /// العودة من الخلفية: الاستطلاع كان متوقفاً مع النظام، فنجلب الحالة فوراً
  /// ونستأنف إن كان النداء ما زال جارياً.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (_stage == _SosStage.preview) {
      // ربما فتح المزوّد تطبيقه أثناء غيابنا — معاينة فورية ثم استمرار البحث.
      unawaited(_refreshPreview());
      if (_previewPoller == null) _startPreviewPolling();
      return;
    }
    if (_stage != _SosStage.searching && _stage != _SosStage.accepted) return;
    unawaited(_pollOnce());
    if (_poller == null) _startPolling();
  }

  void _stopPolling() {
    _poller?.cancel();
    _poller = null;
    _countdown?.cancel();
    _countdown = null;
    _stopPreviewPolling();
  }

  // ---------------------------------------------------------------------------
  // 1) الموافقة والتحديد والمعاينة
  // ---------------------------------------------------------------------------
  Future<void> _agree() async {
    setState(() {
      _errorMessage = null;
      _stage = _SosStage.locating;
    });
    await _locateAndPreview();
  }

  Future<void> _locateAndPreview() async {
    setState(() {
      _stage = _SosStage.locating;
      _isBusy = true;
      _errorMessage = null;
    });

    // تحديد حديث: الطلب لا يكتمل إلا بموقع فعلي، ولا نعتمد موقعاً قديماً.
    final position = await LocationService.instance.getCurrentPosition(
      forceRefresh: true,
      maxLastKnownAge: const Duration(minutes: 2),
    );
    if (!mounted) return;
    if (position == null) {
      setState(() {
        _isBusy = false;
        _stage = _SosStage.locationRequired;
      });
      return;
    }

    _latitude = position.latitude;
    _longitude = position.longitude;
    final localeId = Localizations.localeOf(context).languageCode;
    _addressText = await LocationService.instance.getAddressForLocation(
      position.latitude,
      position.longitude,
      localeId: localeId,
    );
    if (!mounted) return;

    await _loadPreview();
  }

  Future<void> _loadPreview() async {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null) return;
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    try {
      final preview = await _api.preview(
        latitude: lat,
        longitude: lng,
        serviceTypeId: _serviceTypeId,
      );
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _stage = _SosStage.preview;
        _isBusy = false;
      });
      // الشاشة الساكنة ما كانتش تكتشف مزوّداً فتح التطبيق بعد فتحها، فبقى
      // فيه استكشاف مستمر ما دام العميل لم يرسل النداء بعد.
      _startPreviewPolling();
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isBusy = false;
        _stage = _SosStage.failed;
        _errorMessage = RpcErrorTranslator.translate(e, l10n);
      });
    }
  }

  /// استكشاف هادئ لمعاينة المزوّد: بلا مؤشر تحميل وبلا تغيير للمرحلة،
  /// فبطاقة المزوّد تظهر وحدها لحظة توفّره دون وميض في الشاشة.
  Future<void> _refreshPreview() async {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null || _isBusy) return;
    if (_stage != _SosStage.preview) return;
    try {
      final preview = await _api.preview(
        latitude: lat,
        longitude: lng,
        serviceTypeId: _serviceTypeId,
      );
      if (!mounted || _stage != _SosStage.preview || _isBusy) return;
      setState(() => _preview = preview);
    } catch (_) {
      // محاولة صامتة — القادمة بعد ثانية.
    }
  }

  void _startPreviewPolling() {
    _previewPoller?.cancel();
    _previewPoller = Timer.periodic(
      const Duration(seconds: 1),
      (_) => unawaited(_refreshPreview()),
    );
  }

  void _stopPreviewPolling() {
    _previewPoller?.cancel();
    _previewPoller = null;
  }

  /// المخاوف الشائعة — المفتاح ثابت (يرتبط بخدمة الاستهداف) والنص مترجم.
  List<({String key, String label, IconData icon})> _problems(
    AppLocalizations? l10n,
  ) {
    return [
      (
        key: sosProblemFlatTire,
        label: l10n?.sosProblemFlatTire ?? 'عجلة مفرغة',
        icon: Icons.tire_repair_rounded,
      ),
      (
        key: sosProblemBattery,
        label: l10n?.sosProblemBattery ?? 'بطارية',
        icon: Icons.battery_alert_rounded,
      ),
      (
        key: sosProblemEngine,
        label: l10n?.sosProblemEngine ?? 'عطل موتور',
        icon: Icons.car_repair_rounded,
      ),
      (
        key: sosProblemAccident,
        label: l10n?.sosProblemAccident ?? 'حادث',
        icon: Icons.car_crash_rounded,
      ),
      (
        key: sosProblemOther,
        label: l10n?.sosProblemOther ?? 'أخرى',
        icon: Icons.help_outline_rounded,
      ),
    ];
  }

  String? get _problemLabel {
    final key = _problemKey;
    if (key == null) return null;
    for (final item in _problems(AppLocalizations.of(context))) {
      if (item.key == key) return item.label;
    }
    return null;
  }

  /// خدمة الاستهداف المشتقة من المشكلة المختارة (null = ونش على الخادم).
  String? get _serviceTypeId => sosServiceForProblemKey(_problemKey);

  // ---------------------------------------------------------------------------
  // 2) الإرسال والمتابعة
  // ---------------------------------------------------------------------------
  Future<void> _send() async {
    final lat = _latitude;
    final lng = _longitude;
    if (lat == null || lng == null || _isBusy) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });
    _stopPreviewPolling();
    try {
      final snapshot = await _api.request(
        latitude: lat,
        longitude: lng,
        problem: _problemLabel,
        addressText: _addressText,
        serviceTypeId: _serviceTypeId,
      );
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _applySnapshot(snapshot);
      });
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isBusy = false;
        _errorMessage = RpcErrorTranslator.translate(e, l10n);
      });
      // طلب سابق بانتظار تأكيد الإغلاق يمنع حتى النجدة: الطلب المعلّق هو
      // المسار الوحيد، فنعرض حواراً يفتحه مباشرة بدل رسالة مجردة.
      if (_isClosureRequiredError(e)) {
        await _showClosureRequiredDialog();
        if (!mounted) return;
        if (_stage == _SosStage.preview) _startPreviewPolling();
        return;
      }
      AppMessenger.showToast(
        context,
        _errorMessage!,
        background: AppColors.error,
      );
      // فشل الإرسال (مزوّد اختفى مثلاً) لا يوقف الاستكشاف — نكمل البحث.
      if (_stage == _SosStage.preview) _startPreviewPolling();
    }
  }

  static bool _isClosureRequiredError(Object e) {
    if (e is! PostgrestException) return false;
    return e.message.split(':').first.trim() == 'ORDER_CLOSURE_REQUIRED';
  }

  /// حوار «فيه طلب مستني إغلاقك» مع زر يفتح ذلك الطلب من الخادم مباشرة.
  Future<void> _showClosureRequiredDialog() async {
    final l10n = AppLocalizations.of(context);
    final userId = Supabase.instance.client.auth.currentUser?.id;
    String? orderId;
    if (userId != null) {
      try {
        final row = await Supabase.instance.client
            .from('orders')
            .select('id')
            .eq('car_owner_id', userId)
            .eq('status', 'awaiting_completion')
            .order('completion_requested_at', ascending: false)
            .limit(1)
            .maybeSingle();
        orderId = row?['id'] as String?;
      } catch (_) {
        // تعذّرت القراءة — نكتفي بالرسالة دون زر فتح.
      }
    }
    if (!mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n?.orderClosureRequiredTitle ?? 'فيه طلب لسه معلّق'),
        content: Text(
          l10n?.orderClosureRequiredBody ??
              'المزوّد أتمّ خدمة طلب سابق ومستني تأكيدك للإغلاق. مش هتقدر تطلب خدمة جديدة (ولا نجدة) قبل ما تقفله.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n?.activeOrderOk ?? 'تمام'),
          ),
          if (orderId != null)
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                l10n?.orderClosureRequiredOpen ?? 'افتح الطلب المعلّق',
              ),
            ),
        ],
      ),
    );
    if (open == true && orderId != null && mounted) {
      context.push('/request/track?orderId=$orderId');
    }
  }

  Future<void> _resume(String orderId) async {
    try {
      final snapshot = await _api.status(orderId);
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _applySnapshot(snapshot);
      });
      // الطلب المؤكَّد يبقى تحت المتابعة: المزوّد قد ينسحب بعد القبول
      // (sos_provider_withdraw) ويجب أن تظهر الحالة هنا بلا إعادة دخول.
      if (!snapshot.isFailed) {
        _startPolling();
      }
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _isBusy = false;
        _stage = _SosStage.failed;
        _errorMessage = RpcErrorTranslator.translate(e, l10n);
      });
    }
  }

  void _applySnapshot(SosStatusSnapshot snapshot) {
    _snapshot = snapshot;
    final seconds = snapshot.dispatch?.secondsLeft;
    _secondsLeft = (seconds == null || seconds < 0) ? 0 : seconds;

    if (snapshot.order.status == OrderStatus.completed) {
      _stage = _SosStage.completed;
      _stopPolling();
      OwnerLocationSharer.instance.ensureSharing(null);
      return;
    }
    if (snapshot.isAccepted) {
      _stage = _SosStage.accepted;
      // لا نوقف الاستطلاع هنا: الانسحاب بعد القبول أخطر من الانتظار، فيجب
      // أن يصل فوراً بدل الاكتفاء بحالة القبول القديمة.
      OwnerLocationSharer.instance.ensureSharing(snapshot.order.id);
      return;
    }
    if (snapshot.isFailed) {
      _stage = _SosStage.failed;
      _stopPolling();
      OwnerLocationSharer.instance.ensureSharing(null);
      return;
    }
    _stage = _SosStage.searching;
  }

  void _startPolling() {
    _stopPolling();
    _poller = Timer.periodic(_pollInterval, (_) => unawaited(_pollOnce()));
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _stage != _SosStage.searching) return;
      if (_secondsLeft > 0) {
        setState(() => _secondsLeft -= 1);
      }
    });
  }

  Future<void> _pollOnce() async {
    final orderId = _snapshot?.order.id ?? widget.orderId;
    if (orderId == null) return;
    try {
      final snapshot = await _api.status(orderId);
      if (!mounted) return;
      setState(() => _applySnapshot(snapshot));
    } catch (_) {
      // استطلاع واحد فاشل لا ينهي المتابعة — الشبكة قد تعود خلال ثوانٍ.
    }
  }

  Future<void> _cancelRequest() async {
    final orderId = _snapshot?.order.id;
    if (orderId == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.sosCancelTitle ?? 'إلغاء نداء النجدة؟',
      message: l10n?.sosCancelBody ?? 'سيتوقف البحث عن مزوّد الآن.',
      confirmLabel: l10n?.sosCancelYes ?? 'نعم، ألغِ',
      cancelLabel: l10n?.sosCancelKeep ?? 'استمرار البحث',
    );
    if (!confirmed) return;
    try {
      await _api.cancel(orderId);
      if (!mounted) return;
      _stopPolling();
      OwnerLocationSharer.instance.ensureSharing(null);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
        background: AppColors.error,
      );
    }
  }

  void _restart() {
    _stopPolling();
    setState(() {
      _stage = _SosStage.consent;
      _preview = null;
      _snapshot = null;
      _errorMessage = null;
      _problemKey = null;
      _secondsLeft = sosWindowSeconds;
      _isBusy = false;
    });
  }

  /// بطاقة شرح الصفحة: فكرة النجدة، إزاي الخادم يوزّعها، ولحظة ظهور رقم
  /// المزوّد — بنفس نبرة الصفحة وبدون أرقام جهات اتصال مبكّرة.
  void _showGuide() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SosGuideSheet(isDark: isDark, l10n: l10n),
    );
  }

  Future<void> _call(String phone) async {
    final l10n = AppLocalizations.of(context);
    final ok = await _launchTel(phone);
    if (!ok && mounted) {
      AppMessenger.showToast(
        context,
        l10n?.sosCallFailed ?? 'تعذّر فتح تطبيق الاتصال',
        background: AppColors.error,
      );
    }
  }

  static Future<bool> _launchTel(String phone) async {
    try {
      return await launchUrl(
        Uri.parse('tel:$phone'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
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
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          l10n?.sosScreenTitle ?? 'نجدة فورية',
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
        actions: [
          IconButton(
            tooltip: l10n?.sosGuideTitle ?? 'إزاي بتشتغل نجدة فورية؟',
            icon: Icon(
              Icons.info_outline_rounded,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            onPressed: _showGuide,
          ),
        ],
      ),
      body: SafeArea(child: _buildBody(isDark, l10n)),
    );
  }

  Widget _buildBody(bool isDark, AppLocalizations? l10n) {
    switch (_stage) {
      case _SosStage.consent:
        return _buildConsent(isDark, l10n);
      case _SosStage.locating:
        return _buildLocating(isDark, l10n);
      case _SosStage.locationRequired:
        return _buildLocationRequired(isDark, l10n);
      case _SosStage.preview:
        return _buildPreview(isDark, l10n);
      case _SosStage.searching:
        return _buildSearching(isDark, l10n);
      case _SosStage.accepted:
        return _buildAccepted(isDark, l10n);
      case _SosStage.completed:
        return _buildCompleted(isDark, l10n);
      case _SosStage.failed:
        return _buildFailed(isDark, l10n);
    }
  }

  Widget _buildConsent(bool isDark, AppLocalizations? l10n) {
    return _CenterScroll(
      children: [
        _iconBadge(Icons.health_and_safety_rounded, AppColors.sosBlue),
        const SizedBox(height: 20),
        _title(l10n?.sosConsentTitle ?? 'قبل الإرسال', isDark),
        const SizedBox(height: 12),
        _body(
          l10n?.sosConsentBody ??
              'عند الموافقة سيرسل التطبيق موقعك ورقم هاتفك لأقرب مزوّد طوارئ مناسب، '
                  'ليتصل بك ويتأكد من حالتك. التطبيق لا يتقاضى أي رسوم — '
                  'السعر يُتفق عليه بينك وبين المزوّد.',
          isDark,
        ),
        const SizedBox(height: 28),
        _primaryButton(
          label: l10n?.sosConsentAgree ?? 'موافق، ابحث عن مزوّد',
          onPressed: _agree,
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l10n?.sosBack ?? 'رجوع',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLocating(bool isDark, AppLocalizations? l10n) {
    return _CenterScroll(
      children: [
        const SizedBox(height: 8),
        const SizedBox(
          width: 34,
          height: 34,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: AppColors.sosBlue,
          ),
        ),
        const SizedBox(height: 20),
        _title(l10n?.sosPreviewTitle ?? 'تأكيد الإرسال', isDark),
        const SizedBox(height: 10),
        _body(l10n?.sosLocatingBody ?? 'جارٍ تحديد موقعك بدقة…', isDark),
      ],
    );
  }

  Widget _buildLocationRequired(bool isDark, AppLocalizations? l10n) {
    return _CenterScroll(
      children: [
        _iconBadge(Icons.location_off_rounded, AppColors.error),
        const SizedBox(height: 20),
        _title(l10n?.sosScreenTitle ?? 'نجدة فورية', isDark),
        const SizedBox(height: 10),
        _body(
          l10n?.sosLocationRequired ??
              'لازم تفعيل الموقع لإرسال النجدة. فعّل خدمة الموقع ثم أعد المحاولة.',
          isDark,
        ),
        const SizedBox(height: 24),
        _primaryButton(
          label: l10n?.sosOpenLocationSettings ?? 'فتح إعدادات الموقع',
          onPressed: () => Geolocator.openLocationSettings(),
        ),
        const SizedBox(height: 10),
        _secondaryButton(
          label: l10n?.sosRetry ?? 'أعد المحاولة',
          onPressed: _locateAndPreview,
        ),
      ],
    );
  }

  Widget _buildPreview(bool isDark, AppLocalizations? l10n) {
    final preview = _preview;
    final provider = preview?.provider;

    if (provider == null) {
      return _buildNoProviders(isDark, l10n, fallback: preview?.fallback ?? const []);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        _title(l10n?.sosPreviewTitle ?? 'تأكيد الإرسال', isDark),
        const SizedBox(height: 8),
        _body(
          l10n?.sosPreviewBody ??
              'سيُرسل الطلب الآن إلى هذا المزوّد. لو لم يرد خلال دقيقتين سنرسله تلقائياً لمزوّد آخر.',
          isDark,
        ),
        const SizedBox(height: 18),
        SosProviderCard(
          provider: provider,
          title: l10n?.sosPreviewProvider ?? 'أفضل مزوّد مناسب لك',
        ),
        const SizedBox(height: 20),
        Text(
          l10n?.sosProblemTitle ?? 'ما المشكلة؟',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _problems(l10n).map((item) {
            final selected = _problemKey == item.key;
            return ChoiceChip(
              avatar: Icon(
                item.icon,
                size: 15,
                color: selected
                    ? Colors.white
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
              ),
              label: Text(
                item.label,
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
              selectedColor: AppColors.sosBlue,
              backgroundColor:
                  isDark ? AppColors.darkCard : AppColors.lightCard,
              side: BorderSide(
                color: selected
                    ? AppColors.sosBlue
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              onSelected: (_) {
                setState(() => _problemKey = selected ? null : item.key);
                // تغيّرت الخدمة المستهدفة — أعد استكشاف المزوّد المناسب لها.
                unawaited(_refreshPreview());
              },
            );
          }).toList(growable: false),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          _errorText(_errorMessage!, isDark),
        ],
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: _isBusy ? null : _send,
            style: _primaryStyle(),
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
                    l10n?.sosConfirmSend ?? 'أرسل النجدة',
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
          onPressed: _isBusy ? null : _agree,
          child: Text(
            l10n?.sosBack ?? 'رجوع',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearching(bool isDark, AppLocalizations? l10n) {
    final snapshot = _snapshot;
    final dispatch = snapshot?.dispatch;
    final attempt = dispatch?.attempt ?? 1;
    final total = dispatch?.attemptsMax ?? sosMaxAttempts;
    final seconds = _secondsLeft;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        // كل ما يخصّ النداء في شاشة واحدة: حالته وخطواته ومحاولته وموقعه
        // ومشكلته — العميل في موقف حسّاس ولا يصحّ أن ينتقل لشاشة أخرى.
        if (snapshot != null)
          SosTrackingPanel(order: snapshot.order)
        else ...[
          const Center(child: _PulsingCircle()),
          const SizedBox(height: 20),
          _title(
            l10n?.sosSearchingTitle ?? 'جارٍ إرسال نداء النجدة…',
            isDark,
            center: true,
          ),
        ],
        const SizedBox(height: 14),
        _dispatchStrip(attempt, total, seconds, isDark, l10n),
        if (snapshot != null) ...[
          const SizedBox(height: 12),
          _buildOrderDetails(snapshot.order, isDark, l10n),
        ],
        const SizedBox(height: 12),
        _autoUpdateLine(isDark, l10n),
        const SizedBox(height: 18),
        TextButton.icon(
          onPressed: _cancelRequest,
          icon: Icon(
            Icons.close_rounded,
            size: 18,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
          label: Text(
            l10n?.sosCancelRequest ?? 'إلغاء الطلب',
            style: TextStyle(
              fontFamily: 'Cairo',
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// شريط المحاولة والعدّاد — النافذة الحالية من أصل محاولتين.
  Widget _dispatchStrip(
    int attempt,
    int total,
    int seconds,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.radar_rounded, size: 18, color: AppColors.sosBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n?.sosSearchingBody('$attempt', '$total') ??
                  'بانتظار رد المزوّد. المحاولة $attempt من $total.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                height: 1.4,
                color: secondary,
              ),
            ),
          ),
          if (seconds > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.sosBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                l10n?.sosSearchingSeconds('$seconds') ??
                    'متبقي $seconds ثانية',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.sosBlue,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// ملخّص النداء كما هو مسجّل في الطلب: المشكلة والموقع والسيارة.
  Widget _buildOrderDetails(
    Order order,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final rows = <(IconData, String, String)>[];
    final problem = order.notes?.trim() ?? '';
    if (problem.isNotEmpty) {
      rows.add((
        Icons.build_rounded,
        l10n?.sosOrderProblemLabel ?? 'المشكلة',
        problem,
      ));
    }
    final address = order.addressText?.trim() ?? '';
    if (address.isNotEmpty) {
      rows.add((
        Icons.location_on_rounded,
        l10n?.sosOrderLocationLabel ?? 'الموقع',
        address,
      ));
    }
    final vehicle = order.carDisplayName.trim();
    if (vehicle.isNotEmpty) {
      rows.add((
        Icons.directions_car_rounded,
        l10n?.sosOrderVehicleLabel ?? 'السيارة',
        vehicle,
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 16,
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(rows[i].$1, size: 17, color: AppColors.sosBlue),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rows[i].$2,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          color: secondary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        rows[i].$3,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAccepted(bool isDark, AppLocalizations? l10n) {
    final snapshot = _snapshot;
    final provider = snapshot?.provider;
    final order = snapshot?.order;
    final phone = provider?.phoneNumber ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        if (order != null)
          SosTrackingPanel(
            order: order,
            providerName: provider?.fullName ?? '',
            workshopName: provider?.workshopName ?? '',
            avatarId: provider?.avatarId,
            avatarUrl: provider?.avatarUrl,
            onCall: phone.isEmpty ? null : () => _call(phone),
          )
        else ...[
          Center(child: _iconBadge(Icons.verified_rounded, AppColors.success)),
          const SizedBox(height: 16),
          _title(
            l10n?.sosAcceptedTitle ?? 'اطمّن، مزوّد في طريقه إليك',
            isDark,
            center: true,
          ),
        ],
        if (order != null) ...[
          const SizedBox(height: 12),
          _buildOrderDetails(order, isDark, l10n),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            const Icon(
              Icons.share_location_rounded,
              size: 16,
              color: AppColors.sosBlue,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n?.sosLocationSharingOn ??
                    'مشاركة موقعك مع المزوّد مفعّلة أثناء الرحلة.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _autoUpdateLine(isDark, l10n),
      ],
    );
  }

  Widget _buildCompleted(bool isDark, AppLocalizations? l10n) {
    final order = _snapshot?.order;
    return _CenterScroll(
      children: [
        _iconBadge(Icons.task_alt_rounded, AppColors.success),
        const SizedBox(height: 20),
        _title(
          l10n?.sosTrackingCompletedTitle ?? 'تم إتمام نداء النجدة',
          isDark,
          center: true,
        ),
        const SizedBox(height: 10),
        _body(
          l10n?.sosTrackingCompletedBody ??
              'نتمنى أن تكون بخير. يمكنك تقييم تجربتك مع المزوّد من صفحة الطلب.',
          isDark,
          center: true,
        ),
        if (order != null) ...[
          const SizedBox(height: 24),
          _secondaryButton(
            label: l10n?.sosOpenTracking ?? 'متابعة الطلب',
            onPressed: () =>
                context.push('/request/track?orderId=${order.id}'),
          ),
        ],
        const SizedBox(height: 10),
        _primaryButton(
          label: l10n?.sosBack ?? 'رجوع',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildFailed(
    bool isDark,
    AppLocalizations? l10n, {
    List<SosFallbackProvider>? fallback,
  }) {
    final status = _snapshot?.order.status;
    final withdrawn = status == OrderStatus.rejectedByProvider ||
        status == OrderStatus.rejectedByOwner;
    final fallbackList = fallback ?? _snapshot?.fallback ?? const [];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Center(
          child: _iconBadge(
            withdrawn ? Icons.person_off_rounded : Icons.search_off_rounded,
            AppColors.error,
          ),
        ),
        const SizedBox(height: 16),
        _title(
          withdrawn
              ? (l10n?.notificationTitleSosProviderWithdrew ?? 'انسحب المزوّد')
              : (l10n?.sosNoProvidersTitle ?? 'لا يوجد مزوّد متاح الآن'),
          isDark,
          center: true,
        ),
        const SizedBox(height: 8),
        _body(
          _errorMessage ??
              (withdrawn
                  ? (l10n?.notificationBodySosProviderWithdrew ??
                      'اعتذر المزوّد عن طلب النجدة. جرّب مزوّداً آخر أو اتصل بالأرقام المقترحة.')
                  : (l10n?.sosNoProvidersBody ??
                      'جرّب الاتصال بأحد الأرقام المسجّلة في التطبيق، أو أعد المحاولة بعد قليل.')),
          isDark,
          center: true,
        ),
        const SizedBox(height: 20),
        _secondaryButton(
          label: l10n?.sosRetry ?? 'أعد المحاولة',
          onPressed: _restart,
        ),
        if (fallbackList.isNotEmpty) ...[
          const SizedBox(height: 24),
          SosFallbackList(providers: fallbackList),
        ],
      ],
    );
  }

  Widget _buildNoProviders(
    bool isDark,
    AppLocalizations? l10n, {
    required List<SosFallbackProvider> fallback,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Center(child: _iconBadge(Icons.search_off_rounded, AppColors.error)),
        const SizedBox(height: 16),
        _title(l10n?.sosNoProvidersTitle ?? 'لا يوجد مزوّد متاح الآن', isDark, center: true),
        const SizedBox(height: 8),
        _body(
          l10n?.sosNoProvidersBody ??
              'جرّب الاتصال بأحد الأرقام المسجّلة في التطبيق، أو أعد المحاولة بعد قليل.',
          isDark,
          center: true,
        ),
        const SizedBox(height: 12),
        // البحث مستمر في الخلفية كل ثانية: أول مزوّد متاح يظهر هنا وحده.
        _autoUpdateLine(isDark, l10n),
        const SizedBox(height: 20),
        _secondaryButton(
          label: l10n?.sosRetry ?? 'أعد المحاولة',
          onPressed: _restart,
        ),
        if (fallback.isNotEmpty) ...[
          const SizedBox(height: 24),
          SosFallbackList(providers: fallback),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // عناصر مشتركة
  // ---------------------------------------------------------------------------
  Widget _title(String text, bool isDark, {bool center = false}) {
    return Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontFamily: 'Zain',
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
    );
  }

  Widget _body(String text, bool isDark, {bool center = false}) {
    return Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 14,
        height: 1.6,
        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
      ),
    );
  }

  /// سطر صغير يطمئن أن الحالة تتحدّث وحدها — الشاشة تستطلع كل ثانية.
  Widget _autoUpdateLine(bool isDark, AppLocalizations? l10n) {
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: AppColors.sosBlue,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            l10n?.sosAutoUpdating ?? 'الحالة تتحدّث تلقائياً كل ثانية',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: secondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorText(String text, bool isDark) {    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Cairo',
        fontSize: 13,
        color: AppColors.error,
      ),
    );
  }

  Widget _iconBadge(IconData icon, Color color) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 40, color: color),
    );
  }

  ButtonStyle _primaryStyle() {
    return ElevatedButton.styleFrom(
      backgroundColor: AppColors.sosBlue,
      disabledBackgroundColor: AppColors.sosBlue.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 0,
    );
  }

  Widget _primaryButton({required String label, required VoidCallback onPressed}) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        style: _primaryStyle(),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Zain',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _secondaryButton({required String label, required VoidCallback onPressed}) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: AppColors.sosBlue),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Zain',
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppColors.sosBlue,
          ),
        ),
      ),
    );
  }
}

/// عمود ممركز يتمرّر عند الحاجة (شاشات قصيرة تحتاج تمريراً على الأجهزة الصغيرة).
class _CenterScroll extends StatelessWidget {
  const _CenterScroll({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        );
      },
    );
  }
}

/// دائرة نابضة هادئة أثناء البحث — إشارة حركة بلا صراخ لوني.
class _PulsingCircle extends StatefulWidget {
  const _PulsingCircle();

  @override
  State<_PulsingCircle> createState() => _PulsingCircleState();
}

class _PulsingCircleState extends State<_PulsingCircle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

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
        final value = _controller.value;
        return Container(
          width: 96 + value * 18,
          height: 96 + value * 18,
          decoration: BoxDecoration(
            color: AppColors.sosBlue.withValues(alpha: 0.10 + value * 0.06),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(
                color: AppColors.sosBlue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.local_shipping_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
        );
      },
    );
  }
}

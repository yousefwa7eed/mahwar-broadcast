import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/auth/auth_service.dart';
import '../../core/auth/logout_coordinator.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/auth/provider_logout_dialog.dart';
import '../../core/auth/provider_logout_service.dart';
import '../../core/auth/role_gate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/avatar_config.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/notification_model.dart';
import '../../core/models/order.dart';
import '../../core/models/price_revision.dart';
import '../../core/widgets/exact_alarm_permission_prompt.dart';
import '../../core/widgets/incoming_alarm_intro.dart';
import '../../core/models/provider_review.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/input_lock.dart';
import '../../core/services/location_service.dart';
import '../../core/services/order_alarm_service.dart';
import '../../core/services/order_prefetch_service.dart';
import '../../core/services/pending_workplace_store.dart';
import '../../core/services/provider_verification_service.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/services/work_mode_notice.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/distance.dart';
import '../../core/widgets/app_version_label.dart';
import '../../core/widgets/account_exit_flow.dart';
import '../../core/widgets/avatar_edit_badge.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/device_status_strip.dart';
import '../../core/widgets/grouped_card.dart';
import '../../core/widgets/notification_list_row.dart';
import '../../core/widgets/offline_view.dart';
import '../../core/widgets/order_history_card.dart';
import '../../core/widgets/order_report_sheet.dart';
import '../../core/widgets/profile_name_text.dart';
import '../../core/widgets/mark_all_read_button.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/view_all_button.dart';
import '../../core/widgets/support_dialog.dart';
import '../../core/widgets/verified_badge.dart';
import '../../core/widgets/workplace_map_picker.dart';
import '../../l10n/app_localizations.dart';
import '../notifications/notification_actions.dart';
import '../org_dashboard/org_dashboard_data.dart';
import '../org_dashboard/widgets/org_readiness_card.dart';
import '../owner_home/widgets/home_tour_overlay.dart';
import '../owner_home/widgets/nearby_map_card.dart';
import '../price_revision/price_revision_params.dart';
import '../price_revision/widgets/provider_price_change_sheet.dart';
import '../provider_profile/provider_profile_params.dart';
import '../sos/sos_api.dart';
import '../sos/widgets/sos_offer_card.dart';
import 'availability_resolution.dart';
import 'owner_profiles_resolution.dart';
import 'provider_heartbeat.dart';
import 'provider_heartbeat_params.dart';
import 'provider_order_location_sharer.dart';
import 'widgets/active_order_card.dart';
import 'widgets/activity_visibility_note.dart';
import 'widgets/availability_toggle.dart';
import 'widgets/complete_order_sheet.dart';
import 'widgets/org_assign_sheet.dart';
import 'widgets/membership_card.dart';
import 'widgets/membership_dialog.dart';
import 'widgets/nearby_request_card.dart';
import 'widgets/provider_home_header.dart';
import 'widgets/provider_how_to_receive_card.dart';
import 'widgets/provider_location_alert_card.dart';
import 'widgets/provider_reviews_card.dart';
import 'widgets/work_mode_thanks_banner.dart';
import '../../core/services/app_messenger.dart';

class ProviderHomeScreen extends StatefulWidget {
  const ProviderHomeScreen({super.key});

  @override
  State<ProviderHomeScreen> createState() => _ProviderHomeScreenState();
}

class _ProviderHomeScreenState extends State<ProviderHomeScreen>
    with
        WidgetsBindingObserver,
        SkeletonGate<ProviderHomeScreen>,
        SingleTickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;
  int _currentIndex = 0;

  /// حركة تبديل التبويبات: نفس حركة فتح الصفحات (تلاشي + انزلاق خفيف).
  /// القيمة تبدأ ١ حتى لا تدخل الرئيسية بحركة عند أول رسم.
  late final AnimationController _tabController;
  late final CurvedAnimation _tabCurve;
  late final Animation<Offset> _tabOffset;

  bool _isOnline = false;

  // القرار اليدوي للمزوّد مخزّن في قاعدة البيانات (providers.availability_override):
  // 'auto' = الجدول يحكم، 'on' = مفعّل يدوياً، 'off' = مخفي يدوياً. الـ cron
  // يعيدها 'auto' عند حدود الجدول، فيستعيد الجدول السيطرة عند أقرب معاد متغيّر.
  String _availabilityOverride = 'auto';

  // مراقب الجدول: كل ثانيتين نتحقق هل يستوجب الجدول تفعيلاً أم تخفياً ونوحّد
  // is_online معه، لكن فقط عندما يكون القرار 'auto' (لا نجامل قراراً يدوياً).
  Timer? _availabilityPoller;

  // نبضة موقع المزوّد: المسار الوحيد لكتابة الموقع الحيّ. تُرسل فوراً عند
  // فتح الشاشة/التفعيل/العودة للمقدمة ثم كل 60 ثانية، أثناء التوفّر وفي
  // المقدمة فقط. لا نكتب إحداثيات المزوّد مباشرة بعد الآن.
  late final ProviderHeartbeat _heartbeat;

  String _workshopName = '';
  double _providerLat = 0;
  double _providerLng = 0;

  /// مرّ على تسجيل المزوّد يومان — العلامة الزرقاء بجوار اسمه (له وللعملاء).
  bool _isSelfVerified = false;

  // موقع الورشة (خريطة الخدمات) — منفصل عن نبضة الموقع الحيّ. مزوّد الطوارئ
  // وحده قد لا يملك ورشة ثابتة، فلا يُطالب بموقع عمل.
  String _supportScope = 'both';
  double? _workplaceLat;
  double? _workplaceLng;

  bool get _needsWorkplace =>
      _supportScope != 'emergency' && _workplaceLat == null;

  /// جاهزية الحساب من `get_my_org`: وضع العمل والنواقص التي تمنع الظهور.
  MyOrg? _orgReadiness;

  /// تنبيهات عروض الإسناد بانتظار قرار المدير: orderId → نوع الإشعار
  /// (offer_rejected | offer_expired | offer_exhausted). تُعرض داخل بطاقة
  /// الطلب المعلّق وتُمسح بعد إسناد ناجح.
  final Map<String, String> _offerNotices = {};

  /// بانر شكر طريقة العمل — يظهر مرة واحدة ويرفض الظهور خارج الرئيسية.
  bool _showWorkModeThanks = false;

  // طلبات المزوّد النشطة (لوحة التحكم): إسناد أو عرض سعر أو تأكيد —
  // تبقى ظاهرة طوال دورة حياتها النشطة ولا تختفي إلّا عند الإتمام أو الإلغاء/الرفض.
  List<Order> _activeOrders = [];
  bool _isLoadingRequests = true;
  String _addressText = '';
  bool _isLocatingAddress = false;

  /// موقع الجهاز لبطاقة الخريطة — يُجلب مرة واحدة مع العنوان.
  LatLng? _mapLocation;

  /// يزيد مع كل عودة لتبويب اللوحة فتعيد بطاقة الخريطة كشف الموقع ثانيتين.
  int _mapRevealTick = 0;

  /// آراء العملاء على المزوّد: أحدث التعليقات + متوسط التقييم وعدده
  /// (المتوسط من get_provider_details — نفس مصدر صفحته العامة).
  List<ProviderReview> _dashboardReviews = [];
  double _avgRating = 0;
  int _ratingCount = 0;
  bool _reviewsLoading = true;
  bool _reviewsFailed = false;

  /// مراسي الجولة التعريفية الأولى: النشاط، الطلبات، الخريطة، الآراء.
  final GlobalKey _activityTourKey = GlobalKey();
  final GlobalKey _ordersTourKey = GlobalKey();
  final GlobalKey _mapTourKey = GlobalKey();
  final GlobalKey _reviewsTourKey = GlobalKey();
  OverlayEntry? _tourEntry;
  bool _tourCheckStarted = false;

  /// نداءات النجدة التي فُتحت شاشتها تلقائياً مرة واحدة — يمنع إعادة فتح
  /// الشاشة نفسها مع كل استطلاع بينما المزوّد يقرأ تفاصيلها.
  final Set<String> _autoOpenedSosIds = {};

  // أسماء العملاء والعناوين العربية للطلبات (يُحفظ مؤقتاً لتجنب إعادة الجلب)
  final Map<String, String> _ownerNames = {};
  final Map<String, String> _orderAddresses = {};
  final Map<String, String> _ownerAvatarIds = {};
  final Map<String, String> _ownerAvatarUrls = {};

  /// آخر حالة شُغّل لها صوت لكل طلب — يمنع تكرار الصوت عند تحديثات متتالية
  /// لا تغيّر الحالة.
  final Map<String, String> _lastSoundStatus = {};

  /// سجل تعديل السعر لكل طلب مؤكد (مراجعة واحدة كحد أقصى). لا يوجد جدول
  /// مقروء للعميل، فالقراءة عبر get_order_price_revision فقط.
  final Map<String, PriceRevision?> _revisions = {};

  /// رد العميل على تعديل السعر (موافقة/رفض/انتهاء مهلة) يصل كإشعار لحظي،
  /// فنعيد قراءة المراجعات فور وصوله بدل استطلاع دوري كل 20 ثانية.
  StreamSubscription<NotificationModel>? _revisionNotifs;

  /// استطلاع خفيف لقائمة الطلبات النشطة: قناة Realtime قد تسقط حدث وصول
  /// طلب جديد (شبكة/تعليق التطبيق)، فلا نترك الرئيسية بلا بطاقة حتى يعيد
  /// المزوّد فتح الشاشة.
  Timer? _activeOrdersPoller;

  /// هل التطبيق في المقدمة؟ الاستطلاعات الدورية تتوقّف في الخلفية: الشاشة
  /// تبقى حيّة في الذاكرة، فلا معنى لجلب بيانات لا يراها أحد.
  bool _foreground = true;

  /// يجمّع أحداث Realtime المتقاربة (تحديثان لنفس الطلب مثلاً) في إعادة جلب
  /// واحدة بدل جلبين كاملين للقائمتين عن كل حدث.
  Timer? _realtimeReloadDebounce;

  // سجل طلبات المزوّد (تبويب الطلبات)
  List<Order> _providerOrders = [];

  /// هل اكتمل تحميل ناجح (أو وُجدت لقطة جلب مسبق)؟ يمنع مسح رسالة الفشل
  /// عند تحديث قائمة فارغة معروضة.
  bool _ordersLoaded = false;

  /// سبب فشل آخر تحميل لسجل الطلبات — null بعد أي نجاح.
  LoadFailure? _ordersFailure;

  Map<String, String> _serviceNames = {};
  RealtimeChannel? _channel;

  // اشتراك Realtime على صف المزوّد نفسه: يبقى مفتاح التوفّر منسجماً مع
  // قاعدة البيانات عند تغيّر is_online من مصدر خارجي (وظيفة cron) بينما
  // الشاشة مفتوحة. RLS يسمح للمزوّد بقراءة صفّه، لذا لا يُحجب هنا.
  RealtimeChannel? _providerChannel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = AnimationController(
      vsync: this,
      duration: kPageTransitionDuration,
      value: 1,
    );
    _tabCurve = CurvedAnimation(
      parent: _tabController,
      curve: Curves.easeOutCubic,
    );
    _tabOffset = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_tabCurve);
    _heartbeat = ProviderHeartbeat(sendBeat: _sendHeartbeat);
    // لقطة الجلب المسبق عند دخول التطبيق: تمنع انتظار الشبكة بعد الهيكل،
    // ثم يصل التحديث من الخادم في الخلفية دون إخفاء القائمة.
    final cached = OrderPrefetchService.instance.providerOrdersFor(
      _client.auth.currentUser?.id,
    );
    if (cached != null) {
      _providerOrders = cached;
      _ordersLoaded = true;
    }
    _loadProviderData();
    _markProviderActive();
    _loadServiceNames();
    unawaited(
      runWithSkeleton(() async {
        await Future.wait([
          _loadActiveOrders(),
          _loadProviderOrders(),
          _loadDashboardReviews(),
        ]);
      }),
    );
    _subscribeToOrderChanges();
    _subscribeToProviderChanges();
    _startAvailabilityPoller();
    _revisionNotifs = context
        .read<NotificationCubit>()
        .incoming
        .listen(_onRevisionNotification);
    _startActiveOrdersPoller();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // بعد الإطار الأول: Localizations متاحة الآن، فلا ينفجر البحث عنها.
      unawaited(_loadCurrentAddress());
      final cubit = context.read<NotificationCubit>();
      cubit.loadNotifications();
      cubit.subscribeToNotifications();
      unawaited(_maybeStartProviderTour());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabCurve.dispose();
    _tabController.dispose();
    _availabilityPoller?.cancel();
    _revisionNotifs?.cancel();
    _activeOrdersPoller?.cancel();
    _realtimeReloadDebounce?.cancel();
    _heartbeat.dispose();
    ProviderOrderLocationSharer.instance.stop();
    _channel?.unsubscribe();
    _providerChannel?.unsubscribe();
    super.dispose();
  }

  // دورة حياة التطبيق: لا تؤثّر على التوفّر إطلاقاً — لا إخفاء عند الخلفية
  // ولا إرجاع عند العودة. التوفّر يحكمه القرار اليدوي المخزّن + الجدول فقط.
  // نبضة الموقع وحدها تتبع دورة الحياة: تتوقّف في الخلفية وتُستأنف بنبضة
  // فورية عند العودة للمقدمة. أما مشاركة موقع الطلب المؤكَّد فتستمر في
  // الخلفية عبر خدمة أمامية (SharedLocationStream) — العودة فقط تُعجّلها.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _foreground = true;
        _heartbeat.setForeground(true);
        ProviderOrderLocationSharer.instance.refreshNow();
        if (!mounted) return;
        // Realtime لا يعيد بثّ ما فاته أثناء التعليق، لذا نعيد الاشتراك
        // والجلب عند العودة حتى لا تبقى الشاشة على حالة طلب قديمة.
        _channel?.unsubscribe();
        _channel = null;
        _providerChannel?.unsubscribe();
        _providerChannel = null;
        _subscribeToOrderChanges();
        _subscribeToProviderChanges();
        _loadProviderData();
        _markProviderActive();
        _loadActiveOrders();
        _loadProviderOrders();
        _loadDashboardReviews();
        final cubit = context.read<NotificationCubit>();
        cubit.loadNotifications();
        cubit.subscribeToNotifications();
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        _foreground = false;
        _heartbeat.setForeground(false);
    }
  }

  static const String _providerRowColumns =
      'workshop_name, latitude, longitude, is_online, availability_override, '
      'support_scope, workplace_lat, workplace_lng';

  Future<Map<String, dynamic>?> _fetchProviderRow(String userId) async {
    final row = await _client
        .from('providers')
        .select(_providerRowColumns)
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  /// يطبّق موقع الورشة المختار في صفحة التسجيل (المحفوظ محلياً) — لا يوجد
  /// للمزوّد الجديد صف جاهز وقت التسجيل، فأول فتح للوحة بجلسة صاحبه يكتبه
  /// عبر `set_provider_workplace` ثم يمسح التخزين المحلي.
  Future<bool> _applyPendingWorkplaceIfAny(
    Map<String, dynamic> provider,
    String phone,
  ) async {
    final scope = (provider['support_scope'] as String?) ?? 'both';
    if (scope == 'emergency') return false;
    if (provider['workplace_lat'] != null) return false;
    if (phone.isEmpty) return false;

    final pending = await PendingWorkplaceStore.instance.readFor(phone);
    if (pending == null) return false;

    try {
      await _client.rpc(
        'set_provider_workplace',
        params: {
          'p_lat': pending.latitude,
          'p_lng': pending.longitude,
          'p_address': pending.address,
        },
      );
      await PendingWorkplaceStore.instance.clear();
      return true;
    } catch (e) {
      debugPrint('[ProviderHome] pending workplace apply failed: $e');
      return false;
    }
  }

  Future<void> _loadProviderData() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final loaded = await _fetchProviderRow(userId);
      if (loaded == null) return;
      var provider = loaded;

      // كتابة موقع الورشة المعلّق تُغيّر الصف، فنعيد قراءته بعدها.
      final phone = _client.auth.currentUser?.phone ?? '';
      if (await _applyPendingWorkplaceIfAny(provider, phone)) {
        provider = await _fetchProviderRow(userId) ?? provider;
      }

      if (mounted) {
        final online = provider['is_online'] == true;
        setState(() {
          _workshopName = provider['workshop_name'] ?? '';
          _providerLat = (provider['latitude'] as num?)?.toDouble() ?? 0;
          _providerLng = (provider['longitude'] as num?)?.toDouble() ?? 0;
          _isOnline = online;
          _availabilityOverride =
              provider['availability_override'] as String? ?? 'auto';
          _supportScope =
              (provider['support_scope'] as String?) ?? 'both';
          _workplaceLat = (provider['workplace_lat'] as num?)?.toDouble();
          _workplaceLng = (provider['workplace_lng'] as num?)?.toDouble();
        });
        // يُزامن جدولة النبضة مع حالة التوفّر الفعلية: إن كان متاحاً نُرسل
        // نبضة فورية عند الفتح، وإن كان غير متاح لا نُرسل شيئاً.
        _heartbeat.setOnline(online);
      }

      // جاهزية الحساب اختيارية للعرض فقط — فشلها لا يمنع بقية البيانات.
      try {
        final orgRaw = await _client.rpc('get_my_org');
        if (mounted && orgRaw is Map<String, dynamic>) {
          setState(() => _orgReadiness = MyOrg.fromJson(orgRaw));
        }
      } catch (_) {}

      // التوثيق لا يؤخّر تحميل اللوحة: يُقرأ بالتوازي ويظهر عند وصوله.
      unawaited(
        ProviderVerificationService.instance.ensureLoaded([userId]).then((_) {
          if (!mounted) return;
          final verified = ProviderVerificationService.instance.isVerified(
            userId,
          );
          if (verified != _isSelfVerified) {
            setState(() => _isSelfVerified = verified);
          }
        }),
      );
    } catch (e) {
      // silent
    }
    _maybeShowWorkModeThanks();
  }

  /// بانر شكر الإقرار ينتظر تبويب الرئيسية نفسه حتى يُقرأ كاملاً — لا يظهر
  /// وهو غير مرئي (التبويبات محفوظة في IndexedStack) ولا يُستهلك قبل ذلك.
  void _maybeShowWorkModeThanks() {
    if (!mounted || _showWorkModeThanks) return;
    if (!WorkModeNotice.pending || _currentIndex != 0) return;
    WorkModeNotice.pending = false;
    setState(() => _showWorkModeThanks = true);
  }

  /// يفتح منتقي موقع الورشة ثم يحفظه على الخادم ويعكس النتيجة فوراً.
  Future<void> _pickWorkplace() async {
    final l10n = AppLocalizations.of(context);
    final result = await showWorkplaceMapPicker(
      context,
      initialLatitude: _workplaceLat,
      initialLongitude: _workplaceLng,
    );
    if (result == null || !mounted) return;

    try {
      await _client.rpc(
        'set_provider_workplace',
        params: {
          'p_lat': result.latitude,
          'p_lng': result.longitude,
          'p_address': result.address,
        },
      );
      if (!mounted) return;
      setState(() {
        _workplaceLat = result.latitude;
        _workplaceLng = result.longitude;
      });
      AppMessenger.showToast(
        context,
        l10n?.providerWorkplaceSaved ?? 'تم حفظ موقع الورشة.',
        background: AppColors.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// يلغي وقت الخروج المسجّل عند عودة المزوّد للنشاط. مستقل عن نبضة الموقع
  /// (التي تتوقف لو رُفض إذن GPS) وعن is_online (قرار يدوي/جدول).
  Future<void> _markProviderActive() async {
    try {
      await ProviderLogoutService().markActive();
    } catch (_) {
      // أفضل جهد: فشل الشبكة لا يعطّل الواجهة.
    }
  }

  /// يجيب العنوان الحالي الحقيقي للجهاز ويعرضه في أعلى لوحة التحكم.
  ///
  /// [forceRefresh] يُمرَّر true فقط عند طلب المستخدم صراحةً (الضغط على
  /// العنوان)، أما أول تحميل فيكتفي بآخر موقع معروف كي لا ينتظر GPS طويلاً.
  Future<void> _loadCurrentAddress({bool forceRefresh = false}) async {
    if (_isLocatingAddress) return;

    setState(() {
      _isLocatingAddress = true;
      _addressText = '';
    });

    try {
      // تحديد واحد يخدم العنوان وبطاقة الخريطة معاً — لا نطلب GPS مرتين.
      final localeId = Localizations.localeOf(context).languageCode;
      final position = await LocationService.instance.getCurrentPosition(
        forceRefresh: forceRefresh,
      );
      final address = await LocationService.instance.getCurrentAddress(
        forceRefresh: forceRefresh,
        position: position,
        localeId: localeId,
      );

      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _mapLocation = position == null
              ? null
              : LatLng(position.latitude, position.longitude);
          _addressText =
              address ??
              (position != null
                  ? (l10n?.currentLocationLabel ?? 'موقعك الحالي')
                  : '');
        });
      }
    } finally {
      // أي خطأ غير متوقع لا يترك الهيدر معلقاً على «جاري تحديد الموقع».
      if (mounted) setState(() => _isLocatingAddress = false);
    }
  }

  Future<void> _loadServiceNames() async {
    try {
      final response = await _client
          .from('service_types')
          .select('id, name_ar');
      final names = {
        for (final row in response)
          row['id'] as String: row['name_ar'] as String? ?? row['id'] as String,
      };
      // بدون setState تبقى البطاقات المعروضة على معرّف الخدمة الخام (tire)
      // إلى أن يصادف تحديث آخر — الملخّص يجب أن يكون مفهوماً فوراً.
      if (mounted) setState(() => _serviceNames = names);
    } catch (_) {}
  }

  String _serviceName(String id) => _serviceNames[id] ?? id;

  /// آراء العملاء على المزوّد نفسه: التقييمات المعتمدة فقط كما يعيدها
  /// `get_provider_reviews`، والمتوسط/العدد من `get_provider_details` (نفس
  /// مصدر صفحته العامة) حتى يتطابق ما يراه هو مع ما يراه العميل.
  Future<void> _loadDashboardReviews() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    if (mounted) {
      setState(() {
        _reviewsLoading = true;
        _reviewsFailed = false;
      });
    }

    try {
      final results = await Future.wait([
        _client.rpc(
          'get_provider_reviews',
          params: buildProviderReviewsParams(providerId: userId),
        ),
        _client.rpc(
          'get_provider_details',
          params: {'p_provider_id': userId},
        ),
      ]);

      final rawReviews = results[0];
      final reviews = rawReviews is List
          ? rawReviews
                .whereType<Map>()
                .map(
                  (row) =>
                      ProviderReview.fromJson(Map<String, dynamic>.from(row)),
                )
                .toList()
          : <ProviderReview>[];

      final detailsRows = results[1] as List;
      final details = detailsRows.isEmpty
          ? null
          : Map<String, dynamic>.from(detailsRows.first as Map);

      if (!mounted) return;
      setState(() {
        _dashboardReviews = reviews;
        _avgRating = (details?['avg_rating'] as num?)?.toDouble() ?? 0;
        _ratingCount = (details?['rating_count'] as num?)?.toInt() ?? 0;
        _reviewsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reviewsLoading = false;
        // فشل تحديث لا يمسح آراءً معروضة سابقاً في هذه الجلسة.
        _reviewsFailed = _dashboardReviews.isEmpty;
      });
    }
  }

  /// سحب للتحديث في اللوحة: كل ما يراه المزوّد فوق بعضه.
  Future<void> _refreshDashboard() async {
    await Future.wait([
      _loadProviderData(),
      _loadActiveOrders(),
      _loadDashboardReviews(),
    ]);
  }

  /// تبديل التبويب مع حركة الفتح نفسها؛ إعادة النقر على التبويب الحالي
  /// تُبقي المحتوى ساكنًا (بلا حركة بلا تغيير).
  void _selectTab(int index) {
    if (index != _currentIndex) {
      _tabController.forward(from: 0);
    }
    setState(() {
      _currentIndex = index;
      if (index == 0) _mapRevealTick++;
    });
    if (index == 0) _maybeShowWorkModeThanks();
  }

  /// الجولة التعريفية مرة واحدة في العمر: بعد أول إطار، وبعد أن يختفي هيكل
  /// التحميل وتُرسم أقسام اللوحة فعلاً — لا نفتح فتحة على عنصر غير موجود.
  Future<void> _maybeStartProviderTour() async {
    if (_tourCheckStarted) return;
    _tourCheckStarted = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_providerTourStorageKey) == true) {
        if (mounted) unawaited(_maybeExplainAlarmAndPermissions());
        return;
      }
    } catch (_) {
      // بلا تخزين محلي لا نستطيع تسجيل أن الجولة رُئيت — فلا نكرّرها كل فتحة.
      return;
    }

    for (var attempt = 0; attempt < 40; attempt++) {
      if (!mounted) return;
      if (_currentIndex == 0 &&
          ModalRoute.of(context)?.isCurrent == true &&
          !skeletonVisible &&
          _activityTourKey.currentContext != null &&
          _ordersTourKey.currentContext != null &&
          _mapTourKey.currentContext != null &&
          _reviewsTourKey.currentContext != null) {
        _showProviderTour();
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  static const String _providerTourStorageKey = 'provider_home_tour_seen_v1';

  void _showProviderTour() {
    if (!mounted || _tourEntry != null) return;
    final l10n = AppLocalizations.of(context);
    final entry = OverlayEntry(
      builder: (_) => HomeTourOverlay(
        steps: [
          HomeTourStep(
            target: _activityTourKey,
            title: l10n?.providerTourActivityTitle ?? 'حالة النشاط',
            body: l10n?.providerTourActivityBody ?? '',
          ),
          HomeTourStep(
            target: _ordersTourKey,
            title: l10n?.providerTourOrdersTitle ?? 'طلباتك الحالية',
            body: l10n?.providerTourOrdersBody ?? '',
          ),
          HomeTourStep(
            target: _mapTourKey,
            title: l10n?.providerTourMapTitle ?? 'المزوّدين حواليك',
            body: l10n?.providerTourMapBody ?? '',
            // البطاقة نفسها تملك هامشاً أفقياً داخلياً، فالفتحة تُقصّ عليه.
            inset: const EdgeInsets.symmetric(horizontal: 20),
          ),
          HomeTourStep(
            target: _reviewsTourKey,
            title: l10n?.providerTourReviewsTitle ?? 'تقييماتك وتعليقات العملاء',
            body: l10n?.providerTourReviewsBody ?? '',
          ),
        ],
        onFinished: _finishProviderTour,
      ),
    );
    _tourEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _finishProviderTour() {
    _tourEntry?.remove();
    _tourEntry = null;
    // نُعيد الصفحة لأعلاها: الجولة انتهت عند الآراء في الأسفل.
    final activityContext = _activityTourKey.currentContext;
    if (activityContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          activityContext,
          alignment: 0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    unawaited(_markProviderTourSeen());
    unawaited(_maybeExplainAlarmAndPermissions());
  }

  /// بعد تعريف جولة اللوحة: «ليه» منبّه الطلبات قبل أي صفحة نظام — الشرح
  /// (مرة واحدة) ثم طلب صلاحية المنبهات الدقيقة (مرة واحدة أيضاً). أي فشل
  /// يُبتلع داخل كلٍّ منهما فلا يوقف تجربة اللوحة.
  Future<void> _maybeExplainAlarmAndPermissions() async {
    await maybeShowIncomingAlarmIntro(context);
    if (!mounted) return;
    await maybePromptExactAlarmPermission(context);
  }

  Future<void> _markProviderTourSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_providerTourStorageKey, true);
    } catch (_) {
      // الفشل يعني ظهورها مرة أخرى في الفتحة القادمة — مقبول.
    }
  }

  /// الطلبات النشطة لهذا المزوّد: بانتظار عرض سعر (pending)، أو عُرض السعر
  /// ولم يؤكّد العميل بعد (priced)، أو أُكّد وهو قيد التنفيذ (confirmed)، أو
  /// أتمّ المزوّد وبانتظار تأكيد العميل للإغلاق (awaiting_completion).
  /// تختفي البطاقة من القائمة فقط عند انتقال الطلب لحالة نهائية
  /// (completed / cancelled / rejected_by_provider / rejected_by_owner).
  Future<void> _loadActiveOrders({bool silent = false}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || !mounted) return;

    // التحديث الصامت (استطلاع/عودة من شاشة) لا يستبدل القائمة المعروضة
    // بمؤشر تحميل — القائمة تبقى ظاهرة وتُحدَّث في مكانها.
    if (!silent) setState(() => _isLoadingRequests = true);

    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('provider_id', userId)
          .inFilter('status', [
            'pending',
            'priced',
            'confirmed',
            'awaiting_completion',
          ])
          .order('created_at', ascending: false)
          .limit(20);

      final orders = response.map((json) => Order.fromJson(json)).toList()
        ..sort(_activeOrderPriority);

      if (!mounted) return;
      setState(() {
        _activeOrders = orders;
        _isLoadingRequests = false;
      });
      // موقع المزوّد اللحظي للعميل أثناء التنقّل — مستقل عن نبضة التوفّر
      // حتى لا يتوقّف بتفعيل «غير متاح» أثناء الشغل.
      // منبّه الطلب الجديد يظل رنينًا فقط ما دام الطلب بانتظار رد المزوّد.
      unawaited(
        OrderAlarmService.instance.reconcileNewOrders(
          orders
              .where((o) => o.status == OrderStatus.pending && !o.isSos)
              .map((o) => o.id)
              .toSet(),
        ),
      );
      ProviderOrderLocationSharer.instance.syncWithOrders(
        orders,
        userId: userId,
      );
      _enrichActiveOrders(orders);
      unawaited(_loadRevisions(orders));
      _maybeAutoOpenSos(orders);
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRequests = false);
      }
    }
  }

  /// نداء نجدة جديد يستدعي فتح الشاشة الرنّانة تلقائياً — يغطي حالة فتح
  /// التطبيق مباشرة أو سقوط حدث Realtime. يُفتح كل نداء مرة واحدة فقط.
  void _maybeAutoOpenSos(List<Order> orders) {
    if (!mounted) return;
    final pendingSos = orders.where(
      (o) => o.isSos && o.status == OrderStatus.pending,
    );
    for (final order in pendingSos) {
      if (_autoOpenedSosIds.contains(order.id)) continue;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = GoRouter.of(
          context,
        ).routerDelegate.currentConfiguration.uri.path;
        if (current == '/sos/incoming') return;
        _autoOpenedSosIds.add(order.id);
        context.push('/sos/incoming?orderId=${order.id}');
      });
      return;
    }
  }

  /// بانتظار رد المزوّد أولاً (يحتاج قراراً الآن)، ثم المؤكّد، وبانتظار
  /// تأكيد العميل للإغلاق آخراً (لا يحتاج إجراءً من المزوّد)، ثم الأحدث إنشاءً.
  static int _activeOrderPriority(Order a, Order b) {
    int rank(Order order) {
      if (order.status == OrderStatus.pending) return 0;
      if (order.status == OrderStatus.awaitingCompletion) return 2;
      return 1;
    }

    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;
    final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bTime.compareTo(aTime);
  }

  void _startActiveOrdersPoller() {
    _activeOrdersPoller?.cancel();
    _activeOrdersPoller = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted || !_foreground || _isLoadingRequests) return;
      unawaited(_loadActiveOrders(silent: true));
    });
  }

  /// يجلب سجل تعديل السعر للطلبات المؤكدة. الطلبات غير المؤكدة لا يمكن أن
  /// يكون لها مراجعة (الخادم يرفض الطلب خارج confirmed)، والمدخلات القديمة
  /// تُنظَّف كي لا تبقى حالة قرار لطلب خرج من القائمة.
  Future<void> _loadRevisions(List<Order> orders) async {
    final confirmed = orders
        .where((o) => o.status == OrderStatus.confirmed)
        .toList();
    final confirmedIds = confirmed.map((o) => o.id).toSet();
    _revisions.removeWhere((id, _) => !confirmedIds.contains(id));
    if (confirmed.isEmpty) return;

    await mapBounded<Order, void>(confirmed, 3, (order) async {
      try {
        final res = await _client.rpc(
          'get_order_price_revision',
          params: buildGetOrderPriceRevisionParams(orderId: order.id),
        );
        _revisions[order.id] = PriceRevision.fromRpcResult(res);
      } catch (_) {
        // فشل القراءة لا يغيّر الواجهة: البطاقة تبقى بلا مراجعة (وتعيد
        // المحاولة في الاستطلاع التالي أو عند أي تحديث).
      }
    });

    if (mounted) setState(() {});
  }

  /// نتيجة قرار العميل على تعديل السعر تصل كإشعار (`approved` / `rejected` /
  /// `expired`) — نعيد قراءة المراجعة فوراً للطلبات المؤكدة المعروضة.
  void _onRevisionNotification(NotificationModel notification) {
    if (!mounted) return;
    switch (notification.type) {
      case 'price_change_request':
      case 'price_change_approved':
      case 'price_change_rejected':
      case 'price_change_expired':
        final confirmed = _activeOrders
            .where((o) => o.status == OrderStatus.confirmed)
            .toList();
        if (confirmed.isEmpty) return;
        unawaited(_loadRevisions(confirmed));
      case 'offer_rejected':
      case 'offer_expired':
      case 'offer_exhausted':
        final orderId = notification.orderId;
        if (orderId != null) {
          setState(() => _offerNotices[orderId] = notification.type);
        }
        final l10n = AppLocalizations.of(context);
        final text = switch (notification.type) {
          'offer_rejected' =>
            l10n?.orgOfferRejectedNotice ??
                'السواق رفض العرض — اسند لوحدة تانية.',
          'offer_expired' =>
            l10n?.orgOfferExpiredNotice ??
                'السواق ماردّش في الوقت — جرب وحدة تانية.',
          _ =>
            l10n?.orgOfferExhaustedNotice ??
                'مفيش وحدة قبلت العرض — اسند يدوياً.',
        };
        AppMessenger.showToast(context, text, background: AppColors.warning);
        unawaited(_loadActiveOrders(silent: true));
    }
  }

  /// فتح ورقة الإسناد اليدوي: اختيار وحدة متاحة، مع تسعير مسبق إن كان وضع
  /// تسعير المؤسسة والطلب لم يُسعَّر بعد.
  Future<void> _openAssignSheet(Order order, {bool reassign = false}) async {
    final org = _orgReadiness;
    if (org == null) return;
    final assigned = await showOrgAssignSheet(
      context,
      orderId: order.id,
      serviceTypeId: order.serviceTypeId,
      org: org,
      isPriced: (order.offeredPrice ?? 0) > 0,
      serviceName: _serviceName(order.serviceTypeId),
      reassign: reassign,
    );
    if (!mounted) return;
    if (assigned) setState(() => _offerNotices.remove(order.id));
    unawaited(_loadActiveOrders(silent: true));
  }

  /// يفتح نافذة طلب تعديل السعر بعد الكشف (مراجعة واحدة فقط لكل طلب).
  Future<void> _requestPriceChange(Order order) async {
    final l10n = AppLocalizations.of(context);
    final sent = await showProviderPriceChangeSheet(
      context,
      orderId: order.id,
      ownerId: order.carOwnerId,
      currentPrice: order.offeredPrice ?? 0,
      currency: l10n?.egp ?? order.currency,
    );
    if (!sent || !mounted) return;
    AppMessenger.showToast(
      context,
      l10n?.priceChangeSent ?? 'تم إرسال طلب التعديل — بانتظار رد العميل',
      background: AppColors.success,
    );
    await _loadActiveOrders();
  }

  /// بعد رفض العميل السعر الجديد: يكمل المزوّد بالسعر الأصلي أو ينسحب.
  /// الانسحاب يُنهي الطلب (rejected_by_provider) ويخرج من اللوحة تلقائياً.
  Future<void> _decideAfterRejection(Order order, String choice) async {
    final l10n = AppLocalizations.of(context);

    if (choice == RevisionChoice.withdraw) {
      final confirmed = await showConfirmDialog(
        context,
        title: l10n?.priceChangeWithdrawConfirmTitle ?? 'الانسحاب من الطلب؟',
        message:
            l10n?.priceChangeWithdrawConfirmBody ??
            'سيُنهى الطلب ويختار العميل مزوّداً آخر. لا يمكن التراجع.',
        confirmLabel: l10n?.priceChangeWithdrawConfirmLabel ?? 'نعم، انسحب',
        confirmColor: AppColors.error,
      );
      if (confirmed != true || !mounted) return;
    }

    try {
      await _client.rpc(
        'provider_decide_after_rejection',
        params: buildProviderRevisionDecisionParams(
          orderId: order.id,
          choice: choice,
        ),
      );

      if (choice == RevisionChoice.withdraw) {
        unawaited(
          SoundEffectsService.instance.playOrderStatus(
            order.id,
            OrderStatus.rejectedByProvider,
            forProvider: true,
          ),
        );
      }

      if (!mounted) return;
      AppMessenger.showToast(
        context,
        choice == RevisionChoice.withdraw
                ? (l10n?.priceChangeWithdrawnToast ?? 'تم الانسحاب من الطلب')
                : (l10n?.priceChangeContinuedToast ??
                      'تم — سيستمر الطلب بالسعر الأصلي'),
        background: AppColors.success,
      );
      await _loadActiveOrders();
      await _loadProviderOrders();
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// انسحاب المزوّد من نداء نجدة مقبول (بعد القبول) — يُخطَر العميل ويبدأ
  /// الخادم محاولة مزوّد آخر. متاح من البطاقة حتى لو أُغلقت شاشة النداء.
  Future<void> _withdrawSos(Order order) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.sosProviderWithdrawTitle ?? 'الانسحاب من نداء النجدة؟',
      message:
          l10n?.sosProviderWithdrawBody ??
          'سيُخطَر العميل فوراً ويستمر في البحث عن مزوّد آخر. لا يمكن التراجع.',
      confirmLabel: l10n?.sosProviderWithdrawConfirm ?? 'نعم، انسحب',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;

    try {
      await SosApi(_client).withdraw(order.id);
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.sosProviderWithdrawDone ?? 'تم الانسحاب — أُخطر العميل',
        background: AppColors.success,
      );
      await _loadActiveOrders();
      await _loadProviderOrders();
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// يجلب بيانات إضافية لكل طلب نشط — أسماء العملاء عبر RPC دُفعي واحد
  /// آمن (الـ RLS يخفي بقية المستخدمين، والفحص الدُفعي يستبدل N رحلات
  /// متسلسلة برحلة واحدة) والعنوان العربي (reverse geocoding لأن
  /// address_text لا يُحفظ عند إنشاء الطلب، بدفعات متوازية محدودة).
  /// النتائج تُخزّن مؤقتاً؛ والرقم غير المرئي خادميًا يسقط للبديل الافتراضي
  /// كما في الفحص الفردي السابق (fail-closed بلا كشف وجود).
  Future<void> _enrichActiveOrders(List<Order> orders) async {
    if (orders.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final fallbackName = l10n?.notificationCustomerFallback ?? 'العميل';

    final pendingOwnerIds = orders
        .map((o) => o.carOwnerId)
        .where((id) => !_ownerNames.containsKey(id))
        .toSet();
    if (pendingOwnerIds.isNotEmpty) {
      try {
        final res = await _client.rpc(
          'get_public_profiles',
          params: buildGetPublicProfilesParams(
            userIds: pendingOwnerIds.toList(),
          ),
        );
        final resolved = resolveOwnerProfiles(
          rows: res as List<Object?>,
          requestedIds: pendingOwnerIds,
          fallbackName: fallbackName,
        );
        _ownerNames.addAll(resolved.names);
        _ownerAvatarIds.addAll(resolved.avatarIds);
        _ownerAvatarUrls.addAll(resolved.avatarUrls);
      } catch (_) {
        for (final id in pendingOwnerIds) {
          _ownerNames[id] = fallbackName;
        }
      }
    }

    final toGeocode = <Order>[];
    final localeId = mounted
        ? Localizations.localeOf(context).languageCode
        : 'ar';
    for (final order in orders) {
      if (_orderAddresses.containsKey(order.id)) continue;
      final stored = order.addressText?.trim() ?? '';
      final isCoords =
          stored.isNotEmpty &&
          stored.contains(',') &&
          stored.split(',').every((p) => double.tryParse(p.trim()) != null);
      if (stored.isNotEmpty && !isCoords) {
        _orderAddresses[order.id] = stored;
      } else {
        toGeocode.add(order);
      }
    }
    await mapBounded<Order, void>(toGeocode, 4, (order) async {
      _orderAddresses[order.id] = await LocationService.instance
          .getAddressForLocation(
            order.latitude,
            order.longitude,
            localeId: localeId,
          );
    });

    if (mounted) setState(() {});
  }

  /// سجل كل طلبات المزوّد (تبويب الطلبات)
  Future<void> _loadProviderOrders() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    // سكيليتون فقط في التحميل الأول — لا نغطّي قائمة معروضة (ولو فارغة).
    if (!_ordersLoaded && mounted) {
      setState(() => _ordersFailure = null);
    }

    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('provider_id', userId)
          .order('created_at', ascending: false)
          .limit(50);

      final orders = response.map((json) => Order.fromJson(json)).toList();
      OrderPrefetchService.instance.setProviderOrders(userId, orders);

      if (mounted) {
        setState(() {
          _providerOrders = orders;
          _ordersLoaded = true;
          _ordersFailure = null;
        });
      }
    } catch (_) {
      final failure = await classifyLoadFailure();
      if (mounted) {
        setState(() {
          // قائمة قديمة معروضة أهم من رسالة خطأ: نُبقيها ونكتفي بالجلب
          // التالي (سحب للتحديث / عودة المقدمة).
          if (_providerOrders.isEmpty) _ordersFailure = failure;
        });
      }
    }
  }

  void _subscribeToOrderChanges() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    _channel = _client
        .channel('provider-orders-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'provider_id',
            value: userId,
          ),
          callback: (payload) {
            _playOrderEventSound(payload);
            // الصوت فوري، والجلب مُجمَّع: تحديث الحالة والموقع قد يصلان كحدثين
            // متتاليين لنفس الطلب، وكل حدث كان يجلب القائمتين من جديد.
            _scheduleRealtimeReload();
          },
        )
        .subscribe();
  }

  /// إعادة جلب واحدة لكل سلسلة أحداث متقاربة (600 مللي) بدل جلب القائمتين
  /// لكل حدث على حدة.
  void _scheduleRealtimeReload() {
    _realtimeReloadDebounce?.cancel();
    _realtimeReloadDebounce = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      unawaited(_loadActiveOrders());
      unawaited(_loadProviderOrders());
    });
  }

  /// صوت فوري لأحداث الطلب القادمة عبر Realtime: طلب جديد، أو انتقال حالة
  /// قرّره الطرف الآخر (قبول/رفض/إلغاء). أفعال المزوّد نفسه تُصوَّت محلياً بعد
  /// نجاح الـ RPC، ومنع التكرار في الخدمة يوحّد المصدرين.
  void _playOrderEventSound(PostgresChangePayload payload) {
    final record = payload.newRecord;
    final id = record['id'] as String?;
    final statusName = record['status'] as String?;
    final status = statusName == null ? null : Order.tryParseStatus(statusName);
    if (id == null || status == null) return;

    if (payload.eventType == PostgresChangeEvent.insert) {
      _lastSoundStatus[id] = status.name;
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          id,
          status,
          forProvider: true,
        ),
      );
      return;
    }

    if (_lastSoundStatus[id] == status.name) return;
    _lastSoundStatus[id] = status.name;
    unawaited(
      SoundEffectsService.instance.playOrderStatus(
        id,
        status,
        forProvider: true,
      ),
    );
  }

  // يبقي مفتاح التوفّر منسجماً مع is_online في قاعدة البيانات أثناء بقاء
  // الشاشة مفتوحة: عند تقليب cron الحالة عند حدود الجدول (أو أي كتابة
  // خارجية) تُطَبَّق القيمة هنا فوراً. صدى كتابة المزوّد نفسه بلا تأثير
  // (نفس القيمة => لا تغيير الظاهر)، وRLS يسمح للمزوّد بقراءة صفّه.
  void _subscribeToProviderChanges() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    _providerChannel = _client
        .channel('provider-self-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'providers',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: userId,
          ),
          callback: (payload) {
            // نعتمد على is_online وavailability_override من السجل الجديد (الحقيقة
            // في قاعدة البيانات). أي تقليب خارجي — cron عند حدود الجدول، أو تغيير
            // من جهاز/جلسة أخرى — ينعكس هنا فوراً.
            final online = (payload.newRecord['is_online'] ?? false) == true;
            final override =
                payload.newRecord['availability_override'] as String? ?? 'auto';
            if (!mounted ||
                (online == _isOnline && override == _availabilityOverride)) {
              return;
            }
            setState(() {
              _isOnline = online;
              _availabilityOverride = override;
            });
            // تقليب خارجي للتوفّر => نواكب جدولة النبضة (بدء/إيقاف) فوراً.
            _heartbeat.setOnline(online);
          },
        )
        .subscribe();
  }

  Future<void> _toggleOnline(bool val) async {
    // قرار يدوي صريح من المستخدم: نُخزّنه على الصف (on/off) حتى يُحترم رغم
    // الخروج من الشاشة أو إعادة التشغيل، ولا يصحّحه مراقب الجدول حتى تعيده
    // الـ cron إلى 'auto' عند أقرب حدّ للجدول.
    await _setAvailability(val, override: val ? 'on' : 'off');
  }

  /// يكتب حالة التوفّر في قاعدة البيانات ويُبقي الواجهة متطابقة مع النتيجة؛
  /// أي فشل في الحفظ يُعيد الحالة السابقة بصمت.
  ///
  /// [override] غير فارغ عند القرار اليدوي فقط؛ عند التصحيح التلقائي وفق
  /// الجدول نتركه null فلا نلمس availability_override (تبقى 'auto').
  Future<void> _setAvailability(bool val, {String? override}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    final prevOnline = _isOnline;
    final prevOverride = _availabilityOverride;
    setState(() {
      _isOnline = val;
      if (override != null) _availabilityOverride = override;
    });

    try {
      await _client
          .from('providers')
          .update({'is_online': val, 'availability_override': ?override})
          .eq('id', userId);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isOnline = prevOnline;
          _availabilityOverride = prevOverride;
        });
      }
    } finally {
      // بعد استقرار الحالة (نجاح أو تراجع): نُزامن جدولة النبضة مع is_online.
      _heartbeat.setOnline(_isOnline);
    }
  }

  // يبدأ مراقب الجدول: فحص أول فوري (بعد تحميل البيانات) ثم دورة كل 15 ثانية.
  // يعتمد على availability_override الراجع من السيرفر: حين يكون 'auto' يوحّد
  // is_online مع الجدول، وحين يكون قراراً يدوياً ('on'/'off') لا يتدخّل.
  // بلا جدول = تحكّم يدوي كامل. 2 ثانية كانت تستدعي RPC وتُعيد بناء الشاشة
  // (بكل تبويباتها) 30 مرة في الدقيقة بلا داعٍ؛ تغيّر الحالة يصل فوراً عبر
  // قناة providers، فالاستطلاع شبكة أمان فقط.
  void _startAvailabilityPoller() {
    _availabilityPoller?.cancel();
    _pollAvailability();
    _availabilityPoller = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        if (!_foreground) return;
        unawaited(_pollAvailability());
      },
    );
  }

  bool _pollingAvailability = false;

  Future<void> _pollAvailability() async {
    if (!mounted || _pollingAvailability) return;
    _pollingAvailability = true;
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return;

      final result = await _client.rpc(
        'provider_availability_snapshot',
        params: {'p_provider_id': userId},
      );
      final rows = result is List ? result : [result];
      if (rows.isEmpty || !mounted) return;
      final data = Map<String, dynamic>.from(rows.first as Map);
      final hasSchedule = data['has_schedule'] == true;
      final inHours = data['in_hours'] == true;
      final override = data['availability_override'] as String? ?? 'auto';

      // نُزامن القرار اليدوي من السيرفر (قد يكون cron أعاده إلى 'auto').
      if (mounted && override != _availabilityOverride) {
        setState(() => _availabilityOverride = override);
      }

      final action = resolveAvailability(
        hasSchedule: hasSchedule,
        inHours: inHours,
        availabilityOverride: override,
        isOnline: _isOnline,
      );
      switch (action) {
        case AvailabilityAction.goOnline:
          await _setAvailability(true);
        case AvailabilityAction.goOffline:
          await _setAvailability(false);
        case AvailabilityAction.none:
          break;
      }
    } catch (_) {
      // مراقب ثانوي: قطع شبكة مؤقت لا يُزعج المستخدم.
    } finally {
      _pollingAvailability = false;
    }
  }

  /// نبضة واحدة: نجيب أحدث موقع من [LocationService] (منطق آخر موقع معروف/
  /// تحديد مباشر نفسه، بلا أي مكدّس موقع جديد) ونرسله عبر RPC
  /// `provider_heartbeat`. الخادم يقرّر هل يستحق التحديد تحريك الإحداثيات
  /// (دقة ≤ 200م) ويختم وقت الحداثة دائماً. لا نرسل أي مُعرّف مزوّد — الهوية
  /// تُستخرج من التوثيق في الخادم. فشل الشبكة/الصلاحية صامت تماماً.
  Future<void> _sendHeartbeat() async {
    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return;

      final position = await LocationService.instance.getCurrentPosition(
        forceRefresh: true,
      );
      if (position == null) return;

      await _client.rpc(
        'provider_heartbeat',
        params: buildProviderHeartbeatParams(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
        ),
      );
    } catch (_) {
      // صمت تام: لا نُسقِط الواجهة ولا نُسجّل أي إحداثيات (رسالة عامة debug فقط).
      assert(() {
        debugPrint('provider_heartbeat: skipped (network/permission)');
        return true;
      }());
    }
  }

  /// فتح شاشة عرض السعر (انتقال الحالة بيتم جوه RPC provider_set_price).
  /// عند العودة نُحدّث القائمة صامتاً حتى لو لم يصل حدث Realtime.
  Future<void> _acceptOrder(String orderId) async {
    await context.push('/request/quote?orderId=$orderId');
    if (mounted) await _loadActiveOrders(silent: true);
  }

  Future<void> _rejectOrder(String orderId) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.providerRejectOrderConfirmTitle ?? 'رفض الطلب؟',
      message:
          l10n?.providerRejectOrderConfirmBody ??
          'سيتم إخطار العميل وإلغاء هذا الطلب.',
      confirmLabel: l10n?.providerRejectOrderConfirmLabel ?? 'نعم، رفض الطلب',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'provider_reject_order',
          params: {'p_order_id': orderId},
        ),
      );

      unawaited(OrderAlarmService.instance.cancelNewOrder(orderId));
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          orderId,
          OrderStatus.rejectedByProvider,
          forProvider: true,
        ),
      );

      if (mounted) {
        setState(() {
          _activeOrders.removeWhere((o) => o.id == orderId);
        });
      }
    } catch (e) {
      if (!mounted) return;
      // الطلب لم يعد في حالة "بانتظار عرض سعر" (انتهت مدته) → يُزال من اللوحة
      final msg = e.toString();
      if (msg.contains('ORDER_NOT_PENDING') || msg.contains('NOT_ASSIGNED')) {
        setState(() {
          _activeOrders.removeWhere((o) => o.id == orderId);
        });
        AppMessenger.showToast(
          context,
          l10n?.providerOrderNoLongerAvailable ??
                  'هذا الطلب لم يعد متاحاً (ربما انتهت مدته)',
          background: AppColors.warning,
        );
        return;
      }
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// شكوى «تعليق إغلاق»: العميل ساكت أكثر من ساعة على طلب الإغلاق — تصل
  /// للإدارة ومعلّمة بسياقها، والقرار ليس بيد المزوّد.
  Future<void> _fileStallComplaint(String orderId) async {
    await showOrderReportSheet(
      context,
      orderId: orderId,
      reportContext: 'closure_stall',
    );
    if (mounted) _loadActiveOrders();
  }

  Future<void> _completeOrder(String orderId) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showCompleteOrderSheet(context);
    if (choice == null || !mounted) return;

    if (choice == CompleteOrderChoice.reportProblem) {
      await showOrderReportSheet(context, orderId: orderId);
      if (mounted) _loadActiveOrders();
      return;
    }

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'provider_complete_order',
          params: {'p_order_id': orderId},
        ),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          orderId,
          OrderStatus.awaitingCompletion,
          forProvider: true,
        ),
      );

      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.providerCompletionRequestedToast ??
              'اتبع العميل لحد ما يأكّد الإغلاق — العملية بتتحسبلك بعد الإغلاق',
          background: AppColors.success,
        );
        _loadProviderOrders();
        _loadActiveOrders();
      }
    } catch (e) {
      if (mounted) {
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, l10n),
          background: AppColors.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final tabs = SafeArea(
      child: FadeTransition(
        opacity: _tabCurve,
        child: SlideTransition(
          position: _tabOffset,
          child: IndexedStack(
            index: _currentIndex,
            children: [
              _buildDashboardTab(context, isDark, l10n),
              _buildOrdersTab(context, isDark, l10n),
              _buildNotificationsTab(context, isDark, l10n),
              _buildProfileTab(context, isDark, l10n),
            ],
          ),
        ),
      ),
    );

    final backgroundColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return LayoutBuilder(
      builder: (context, constraints) {
        // الشاشات المتوسطة والكبيرة (تابلت/قابل للطي): شريط جانبي وعمود
        // محتوى بعرض محدود، بدل شريط سفلي يمتد بعرض الجهاز كاملًا.
        if (constraints.maxWidth < 600) {
          return Scaffold(
            backgroundColor: backgroundColor,
            body: tabs,
            bottomNavigationBar: _buildBottomNav(context, isDark, l10n),
          );
        }
        return Scaffold(
          backgroundColor: backgroundColor,
          // الشريط الجانبي يمتد لحدود الشاشة تحت شريط الحالة وشريط الإيماءات،
          // فيبقى سطح واحد متصل بدل شريط أبيض منفصل فوقه.
          body: SafeArea(
            top: false,
            bottom: false,
            child: Row(
              children: [
                _buildNavRail(context, isDark, l10n),
                Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.paddingOf(context).top,
                  ),
                  child: VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: SizedBox.expand(child: tabs),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// بطاقة دعوة لتحديد موقع الورشة — تظهر لمزوّد الورشة/الاثنين فقط ما دام
  /// الموقع غير محدد، لأن خريطة الخدمات لا تعرضه قبل ذلك.
  /// بانر دائم في وضع التوزيع اليدوي: الحملة الوحيدة القائمة أن الطلب ينتظر
  /// قرار المدير — بلا إسناد لن يصل لأي سواق.
  Widget _buildManualDispatchBanner(AppLocalizations? l10n, bool isDark) {
    final primary = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orangePrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.orangePrimary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.orangePrimary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.touch_app_rounded,
              size: 20,
              color: AppColors.orangePrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.orgManualBannerTitle ??
                      'وضع التوزيع اليدوي شغّال',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n?.orgManualBannerBody ??
                      'خليك قريب من التطبيق واسند الطلبات لوحدة بنفسك — أول ما يوصلك طلب هتلاقيه هنا.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    height: 1.55,
                    color: secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkplaceInviteCard(AppLocalizations? l10n, bool isDark) {    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: isDark ? AppColors.darkCard : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _pickWorkplace,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.store_mall_directory_outlined,
                  color: AppColors.orangePrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.providerWorkplaceMissingTitle ??
                          'موقع ورشتك غير محدد',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n?.providerWorkplaceMissingBody ??
                          'عميل خريطة الخدمات مش شايفك لأن موقع ورشتك مش محدد. حدده عشان تظهر على الخريطة.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        height: 1.5,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n?.providerWorkplaceMissingCta ??
                          'حدد موقع ورشتك',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.orangePrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardTab(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    // أول تحميل وسحب للتحديث: هيكل الصفحة كاملة. حدّه الزمني في SkeletonGate
    // يضمن ظهوره حتى لو كانت بيانات الجلب المسبق جاهزة.
    if (skeletonVisible) {
      return const ProviderDashboardSkeleton();
    }

    final unreadNotifications = context
        .watch<NotificationCubit>()
        .state
        .unreadCount;

    return RefreshIndicator(
      onRefresh: () => runWithSkeleton(_refreshDashboard),
      color: AppColors.orangePrimary,
      child: SingleChildScrollView(
        // سحب التحديث يحتاج فيزياء تسمح بالتمرير دائماً، وإلا لم يظهر المؤشر
        // حين لا يملأ المحتوى الشاشة.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          ProviderHomeHeader(
            addressText: _addressText,
            isLocatingAddress: _isLocatingAddress,
            onAddressTap: () => _loadCurrentAddress(forceRefresh: true),
            unreadNotifications: unreadNotifications,
            onNotificationTap: () => _selectTab(2),
            isVerified: _isSelfVerified,
          ),
          const SizedBox(height: 20),

          Text(
            l10n?.providerActivityStatusTitle ?? 'حالة النشاط',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),

          AvailabilityToggle(
            key: _activityTourKey,
            isOnline: _isOnline,
            onToggle: _toggleOnline,
          ),

          // حالة الظهور المؤقتة تحت الزر: تتبدّل معه وتختفي بعد 5 ثوان.
          ActivityVisibilityNote(isOnline: _isOnline),

          // مزوّد ورشة بلا موقع عمل: لا يظهر على خريطة الخدمات حتى يحدده.
          if (_needsWorkplace) ...[
            const SizedBox(height: 14),
            _buildWorkplaceInviteCard(l10n, isDark),
          ],
          if (_showWorkModeThanks) ...[
            const SizedBox(height: 14),
            WorkModeThanksBanner(
              isDark: isDark,
              onFinished: () {
                if (mounted) setState(() => _showWorkModeThanks = false);
              },
            ),
          ],
          // جاهزية الظهور: تُحسب على الخادم من الوحدات القابلة للتشغيل.
          // تُعرض هنا للنواقص القابلة للحل فقط؛ حالتا «ظاهر» و«جاهز غير متاح»
          // يغطيهما سطر الحالة المؤقت أسفل زر النشاط، فلا تبقى رسالة دائمة.
          if (_orgReadiness?.hasReadiness == true &&
              _orgReadiness!.missing.isNotEmpty) ...[
            const SizedBox(height: 14),
            OrgReadinessCard(
              org: _orgReadiness!,
              isDark: isDark,
              onAction: (code) async {
                final org = _orgReadiness!;
                final opensWorkMode = code == 'declare_work_mode' ||
                    (!org.isCompany && code == 'unit_vehicle');
                if (opensWorkMode) {
                  final saved = await showWorkModeSheet(context, org: org);
                  if (saved) await _loadProviderData();
                  return;
                }
                if (!mounted) return;
                await context.push('/org');
                if (mounted) await _loadProviderData();
              },
            ),
          ],
          if (_orgReadiness != null &&
              _orgReadiness!.isCompany &&
              _orgReadiness!.isManualDispatch) ...[
            const SizedBox(height: 14),
            _buildManualDispatchBanner(l10n, isDark),
          ],
          const SizedBox(height: 24),

          Row(
            key: _ordersTourKey,
            children: [
              Text(
                l10n?.currentOrdersTitle ?? 'طلباتك الحالية',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(width: 8),
              if (_activeOrders.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orangePrimary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_activeOrders.length}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // موقع المزوّد هو ما يتابعه العميل، وهو شرط الإتمام على الخادم —
          // بانر ثابت أثناء الطلب المؤكَّد إن توقّف الإرسال أو قُفل الموقع.
          if (_activeOrders.any((o) => o.status == OrderStatus.confirmed)) ...[
            ProviderLocationAlertCard(
              lastSentAt: ProviderOrderLocationSharer.instance.lastSentAt,
              blocked: ProviderOrderLocationSharer.instance.blocked,
              sharing: ProviderOrderLocationSharer.instance.sharing,
            ),
            const SizedBox(height: 12),
          ],

          // تبديل ناعم بين «جاري التحميل» ورسالة الفراغ وقائمة الطلبات: لما يصل
          // طلب على جهاز تاني تختفي الرسالة بانطواء وتلاشي والبطاقة تدخل
          // مكانها، بدل القفزة المفاجئة.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => SizeTransition(
              sizeFactor: animation,
              alignment: const Alignment(-1.0, -1.0),
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: _isLoadingRequests
                ? const Padding(
                    key: ValueKey('requests-loading'),
                    padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.orangePrimary,
                ),
              ),
            )
                : _activeOrders.isEmpty
                ? Container(
                    key: const ValueKey('requests-empty'),
                    width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.inbox_outlined,
                    size: 44,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n?.noNearbyRequests ?? 'لا توجد طلبات معيّنة لك حالياً',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n?.providerOrdersEmptyHint ??
                        'فعّل حالتك على «متاح» وحدّد مواعيد عملك وموقع ورشتك، والطلبات القريبة هتوصل على طول.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      height: 1.5,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            )
                : ListView.separated(
                    key: const ValueKey('requests-list'),
                    shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _activeOrders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = _activeOrders[index];
                final distanceMeters = optionalDistanceMeters(
                  _providerLat,
                  _providerLng,
                  order.latitude,
                  order.longitude,
                );
                if (order.isSos && order.status == OrderStatus.pending) {
                  return SosOfferCard(
                    order: order,
                    distanceMeters: distanceMeters,
                    onOpen: () =>
                        context.push('/sos/incoming?orderId=${order.id}'),
                  );
                }

                final canPriceChange =
                    !order.isSos && order.status == OrderStatus.confirmed;
                final activeCard = ActiveOrderCard(
                  customerName:
                      _ownerNames[order.carOwnerId] ??
                      (l10n?.notificationCustomerFallback ?? 'العميل'),
                  carMake: order.carMake,
                  carModel: order.carModel,
                  carYear: order.carYear,
                  brandId: order.carBrandId,
                  carTrim: order.carTrim,
                  carColor: order.carColor,
                  carPlate: order.carPlate,
                  issueType: _serviceName(order.serviceTypeId),
                  address: _orderAddresses[order.id] ?? '',
                  attachments: order.attachments ?? const [],
                  orderId: order.id,
                  status: order.status,
                  statusLabel: order.statusLabel(l10n),
                  offeredPrice: order.offeredPrice,
                  latitude: order.latitude,
                  longitude: order.longitude,
                  createdAt: order.createdAt,
                  onComplete: order.status == OrderStatus.confirmed
                      ? () => _completeOrder(order.id)
                      : null,
                  completionOverdue: order.isCompletionOverdue,
                  onStallComplaint: order.isCompletionOverdue
                      ? () => _fileStallComplaint(order.id)
                      : null,
                  revision: _revisions[order.id],
                  onRequestPriceChange: canPriceChange
                      ? () => _requestPriceChange(order)
                      : null,
                  onRevisionDecision: canPriceChange
                      ? (choice) => _decideAfterRejection(order, choice)
                      : null,
                  onLocationTap: () =>
                      context.push('/request/map?orderId=${order.id}'),
                );

                if (!order.isSos || order.status != OrderStatus.confirmed) {
                  if (order.status != OrderStatus.pending) return activeCard;

                  final org = _orgReadiness;
                  final manager = org != null && org.isCompany;
                  final noticeType = _offerNotices[order.id];
                  final notice = switch (noticeType) {
                    'offer_rejected' =>
                      l10n?.orgOfferRejectedNotice ??
                          'السواق رفض العرض — اسند لوحدة تانية.',
                    'offer_expired' =>
                      l10n?.orgOfferExpiredNotice ??
                          'السواق ماردّش في الوقت — جرب وحدة تانية.',
                    'offer_exhausted' =>
                      l10n?.orgOfferExhaustedNotice ??
                          'مفيش وحدة قبلت العرض — اسند يدوياً.',
                    _ => null,
                  };
                  // المدير اليدوي: زر الإسناد دائم. التوزيع التلقائي يتدخل
                  // المدير فيه فقط بعد إشعار (رفض/انتهاء/استنفاد).
                  final needsAssign =
                      manager && (org.isManualDispatch || noticeType != null);

                  return NearbyRequestCard(
                    customerName:
                        _ownerNames[order.carOwnerId] ??
                        (l10n?.notificationCustomerFallback ?? 'العميل'),
                    carMake: order.carMake,
                    carModel: order.carModel,
                    carYear: order.carYear,
                    brandId: order.carBrandId,
                    carTrim: order.carTrim,
                    carColor: order.carColor,
                    carPlate: order.carPlate,
                    issueType: _serviceName(order.serviceTypeId),
                    distanceMeters: distanceMeters,
                    address: _orderAddresses[order.id] ?? '',
                    notes: order.notes,
                    attachments: order.attachments ?? const [],
                    createdAt: order.createdAt,
                    deadline: order.respondDeadline,
                    primaryLabel: !needsAssign
                        ? null
                        : (noticeType == 'offer_exhausted'
                              ? (l10n?.orgManualAssignFallbackLabel ??
                                    'إسناد يدوي')
                              : noticeType != null
                              ? (l10n?.orgReassignAction ??
                                    'إعادة إسناد لوحدة تانية')
                              : (l10n?.orgAssignAction ?? 'إسناد لوحدة')),
                    notice: notice,
                    onOpen: !needsAssign
                        ? () => _acceptOrder(order.id)
                        : () => _openAssignSheet(
                            order,
                            reassign: noticeType != null,
                          ),
                    onReject: () => _rejectOrder(order.id),
                    onLocationTap: () =>
                        context.push('/request/map?orderId=${order.id}'),
                    customerAvatarId: _ownerAvatarIds[order.carOwnerId],
                    customerAvatarUrl: _ownerAvatarUrls[order.carOwnerId],
                  );
                }

                // نداء نجدة مقبول: الانسحاب متاح من البطاقة نفسها لا
                // من شاشة النداء فقط (قد يغلقها المزوّد بعد القبول).
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    activeCard,
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton.icon(
                        onPressed: () => _withdrawSos(order),
                        icon: const Icon(Icons.exit_to_app_rounded, size: 16),
                        label: Text(
                          l10n?.sosProviderWithdrawAction ?? 'الانسحاب من الطلب',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // نافذة الخريطة تبقى حافزاً للمزوّد نفسه: يرى من يعمل حواليه.
          NearbyMapCard(
            key: _mapTourKey,
            onTap: () => context.push('/request/providers-map'),
            location: _mapLocation,
            isLocating: _isLocatingAddress,
            revealTick: _mapRevealTick,
            horizontalPadding: 0,
          ),
          const SizedBox(height: 24),

          ProviderReviewsCard(
            key: _reviewsTourKey,
            average: _avgRating,
            ratingCount: _ratingCount,
            reviews: _dashboardReviews,
            isLoading: _reviewsLoading,
            failed: _reviewsFailed,
            onRetry: _loadDashboardReviews,
            onViewAll: _ratingCount > 0
                ? () {
                    final userId = _client.auth.currentUser?.id;
                    if (userId == null) return;
                    context.push('/provider/profile?providerId=$userId');
                  }
                : null,
          ),
          const SizedBox(height: 24),

          const ProviderHowToReceiveCard(),
        ],
        ),
      ),
    );
  }

  Widget _buildOrdersTab(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    if (skeletonVisible) {
      return const OrderListSkeleton(showSectionHeader: true);
    }

    if (_providerOrders.isEmpty && _ordersFailure != null) {
      return _ordersFailure == LoadFailure.offline
          ? OfflineView(onRetry: _loadProviderOrders)
          : LoadFailedView(
              message: l10n?.ordersLoadFailed ?? 'تعذّر تحميل الطلبات',
              onRetry: _loadProviderOrders,
            );
    }

    final header = GroupedSectionHeader(
      title: l10n?.orderHistory ?? 'سجل الطلبات',
      action: ViewAllButton(
        label: l10n?.viewAll ?? 'عرض الكل',
        onPressed: () => context.push('/orders/provider'),
        playHint: _currentIndex == 1,
      ),
    );

    // صفحة ← كارت كبير ← قائمة: نفس شكل تبويب العميل بالكامل — نفس العنوان
    // ونفس حالة الفراغ داخل الكارت، مع أزرار الإجراء (عرض سعر/رفض/إتمام)
    // أسفل صف الطلب نفسه.
    return RefreshIndicator(
      onRefresh: () => runWithSkeleton(_loadProviderOrders),
      color: AppColors.orangePrimary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: GroupedCard(
          header: header,
          children: _providerOrders.isEmpty
              ? [_buildEmptyOrdersSection(isDark, l10n)]
              : [
                  for (final order in _providerOrders)
                    OrderHistoryCard(
                      order: order,
                      flat: true,
                      onTap: () => context.push(
                        '/orders/provider/detail?orderId=${order.id}',
                      ),
                      footer: _buildProviderOrderActions(context, l10n, order),
                    ),
                ],
        ),
      ),
    );
  }

  /// حالة الفراغ داخل كارت القائمة — نفس شكل تبويب العميل: أيقونة هادئة
  /// وعبارة واحدة بلا زر.
  Widget _buildEmptyOrdersSection(bool isDark, AppLocalizations? l10n) {
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    return SizedBox(
      height: 220,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : AppColors.lightBorder)
                    .withValues(alpha: isDark ? 0.05 : 0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                size: 30,
                color: secondary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n?.noOrdersCurrently ?? 'لا توجد طلبات حالياً',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// أزرار الإجراء على الطلب حسب حالته — null حين لا يوجد إجراء متاح.
  Widget? _buildProviderOrderActions(
    BuildContext context,
    AppLocalizations? l10n,
    Order order,
  ) {
    if (order.status == OrderStatus.confirmed) {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () => _completeOrder(order.id),
          icon: const Icon(Icons.done_all_rounded, size: 18),
          label: Text(
            l10n?.completeOrder ?? 'إتمام الطلب',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.success,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(38),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      );
    }

    if (order.status == OrderStatus.awaitingCompletion) {
      if (order.isCompletionOverdue) {
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _fileStallComplaint(order.id),
            icon: const Icon(Icons.flag_outlined, size: 18),
            label: Text(
              l10n?.providerStallComplaint ?? 'العميل مش بيرد — قدّم شكوى',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size.fromHeight(38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        );
      }
      return Row(
        children: [
          const Icon(
            Icons.hourglass_top_rounded,
            size: 16,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n?.providerAwaitingClosureTitle ??
                  'بانتظار تأكيد العميل للإغلاق',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.warning,
              ),
            ),
          ),
        ],
      );
    }

    if (order.status != OrderStatus.pending) return null;

    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () => _acceptOrder(order.id),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orangePrimary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              l10n?.providePriceOffer ?? 'تقديم عرض سعر',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: () => _rejectOrder(order.id),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size.fromHeight(38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              l10n?.reject ?? 'رفض',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.error,
              ),
            ),
          ),
        ),
      ],
    );
  }



  Widget _buildNotificationsTab(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final state = context.watch<NotificationCubit>().state;
    final cubit = context.read<NotificationCubit>();

    if (skeletonVisible || (state.notifications.isEmpty && state.isLoading)) {
      return const NotificationListSkeleton(showSectionHeader: true);
    }

    if (state.notifications.isEmpty && state.errorCode != null) {
      return state.errorCode == NotificationCubit.errorOffline
          ? OfflineView(onRetry: () => cubit.loadNotifications(force: true))
          : LoadFailedView(
              message: l10n?.notificationsLoadFailed ?? 'تعذّر تحميل الإشعارات',
              onRetry: () => cubit.loadNotifications(force: true),
            );
    }

    final header = GroupedSectionHeader(
      title: l10n?.notifications ?? 'الإشعارات',
      action: MarkAllReadButton(
        hasUnread: state.unreadCount > 0,
        isDark: isDark,
        playHint: _currentIndex == 2,
        label: l10n?.markAllReadHint ?? 'تمييز كمقروءة',
        onPressed: () => markAllNotificationsRead(context, l10n),
      ),
    );

    return RefreshIndicator(
      onRefresh: () =>
          runWithSkeleton(() => cubit.loadNotifications(force: true)),
      color: AppColors.orangePrimary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: GroupedCard(
          header: header,
          children: state.notifications.isEmpty
              ? [
                  _buildEmptyNotificationsSection(isDark, l10n),
                ]
              : [
                  for (final notification in state.notifications)
                    NotificationListRow(
                      notification: notification,
                      // معالج موحّد مع صفحة الإشعارات وتبويب العميل: deep link
                      // خارجي / home / طلب / إشعار عام (شاشة التفاصيل).
                      onTap: () =>
                          openNotificationFromList(context, notification),
                    ),
                ],
        ),
      ),
    );
  }

  /// حالة الفراغ داخل كارت الإشعارات — نفس لغة تبويب العميل.
  Widget _buildEmptyNotificationsSection(bool isDark, AppLocalizations? l10n) {
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    return SizedBox(
      height: 220,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : AppColors.lightBorder)
                    .withValues(alpha: isDark ? 0.05 : 0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.notifications_off_rounded,
                size: 30,
                color: secondary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n?.noNewNotifications ?? 'لا توجد إشعارات جديدة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildProfileTab(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final settingsCubit = context.watch<AppSettingsCubit>();
    final isArabic = settingsCubit.state.locale.languageCode == 'ar';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const SizedBox(height: 20),
          // الأفاتار الحقيقي للحساب (ويُفتح منه اختيار الصورة) بدل دائرة عامة
          // — نفس نمط إعدادات العميل.
          BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              final AppRole? role = state is ProfileLoaded
                  ? AppRole.tryParse(state.profile.role)
                  : null;
              final String? avatarId = state is ProfileLoaded
                  ? state.profile.avatarId
                  : null;
              final String? photoUrl = state is ProfileLoaded
                  ? state.profile.avatarUrl
                  : null;
              return AvatarEditBadge(
                size: 92,
                borderRadius: 92 * 0.28,
                onTap: role == null
                    ? null
                    : () =>
                          context.push('/profile/avatar?role=${role.dbValue}'),
                child: AvatarWidget(
                  avatarId: avatarId,
                  role: role?.dbValue ?? '',
                  size: 92,
                  photoUrl: photoUrl,
                  heroTag: 'avatar-me',
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          // اسم الورشة أولوية؛ وعند غيابه (أو أثناء تحميل الملف الشخصي)
          // يظهر شيمر مكان الاسم مع إعادة محاولة عند الخطأ.
          if (_workshopName.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _workshopName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
                if (_isSelfVerified) ...[
                  const SizedBox(width: 6),
                  const VerifiedBadge(size: 20),
                ],
              ],
            )
          else
            ProfileNameText(
              emptyFallback: l10n?.serviceProvider ?? 'مقدم الخدمة',
              skeletonWidth: 180,
              skeletonHeight: 36,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          const SizedBox(height: 32),
          _buildSectionLabel(
            l10n?.settingsSectionAccount ?? 'الحساب',
            isDark,
          ),
          _buildProfileCardGroup(
            isDark: isDark,
            children: [
              _buildProfileOptionItem(
                context,
                icon: Icons.person_outline_rounded,
                gradient: AppColors.iconBlueTile,
                title: l10n?.profile ?? 'الملف الشخصي',
                isDark: isDark,
                onTap: () => context.push('/profile'),
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.language_rounded,
                gradient: AppColors.iconAmberTile,
                title:
                    '${l10n?.languageLabel ?? 'اللغة'}: ${l10n?.currentLanguage ?? (isArabic ? 'العربية' : 'English')}',
                isDark: isDark,
                showArrow: false,
                onTap: () => settingsCubit.toggleLocale(),
              ),
              _buildProfileOptionItem(
                context,
                icon: isDark
                    ? Icons.dark_mode_rounded
                    : Icons.light_mode_rounded,
                gradient: AppColors.iconPurpleTile,
                // القيمة المعروضة هي الوضع الحالي فعلًا، لا لغة الواجهة.
                title: isDark
                    ? (l10n?.darkMode ?? 'الوضع الداكن')
                    : (l10n?.lightMode ?? 'الوضع الفاتح'),
                isDark: isDark,
                showArrow: false,
                onTap: () => settingsCubit.toggleTheme(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // لوحة المؤسسة وبيانات الورشة وتخصصاتها مدمجة في صفحة واحدة.
          _buildSectionLabel(
            l10n?.myWorkshop ?? 'ورشتي',
            isDark,
          ),
          _buildProfileCardGroup(
            isDark: isDark,
            children: [
              _buildProfileOptionItem(
                context,
                icon: Icons.dashboard_customize_outlined,
                gradient: AppColors.iconBlueTile,
                title: l10n?.myWorkshop ?? 'ورشتي',
                isDark: isDark,
                onTap: () async {
                  await context.push('/org');
                  _loadProviderData();
                },
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.schedule_rounded,
                gradient: AppColors.iconAmberTile,
                title: l10n?.workingHours ?? 'ساعات العمل',
                isDark: isDark,
                onTap: () => context.push('/provider/schedule'),
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.badge_outlined,
                gradient: AppColors.iconPurpleTile,
                title: l10n?.providerPublicProfileMenu ?? 'ملفي العام',
                isDark: isDark,
                onTap: () {
                  final providerId = _client.auth.currentUser?.id;
                  if (providerId == null) return;
                  context.push('/provider/profile?providerId=$providerId');
                },
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.qr_code_2_rounded,
                gradient: AppColors.iconSlateTile,
                title: l10n?.providerQrTitle ?? 'رمز QR الخاص بي',
                isDark: isDark,
                onTap: () {
                  final providerId = _client.auth.currentUser?.id;
                  if (providerId == null) return;
                  context.push('/provider/qr?providerId=$providerId');
                },
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.lock_outline_rounded,
                gradient: AppColors.iconGrayTile,
                title: l10n?.changePassword ?? 'تغيير كلمة المرور',
                isDark: isDark,
                onTap: () => context.push('/profile/change-password'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildSectionLabel(
            l10n?.membershipSectionTitle ?? 'العضوية',
            isDark,
          ),
          MembershipCard(
            isDark: isDark,
            onTap: () =>
                showMembershipDialog(context, workshopName: _workshopName),
          ),
          const SizedBox(height: 20),
          _buildSectionLabel(
            l10n?.settingsSectionSupportLegal ?? 'الدعم والقانون',
            isDark,
          ),
          _buildProfileCardGroup(
            isDark: isDark,
            children: [
              _buildProfileOptionItem(
                context,
                icon: Icons.headset_mic_outlined,
                gradient: AppColors.iconRoseTile,
                title: isArabic
                    ? 'الدعم والشكاوى والاقتراحات'
                    : 'Support & Complaints',
                isDark: isDark,
                showArrow: false,
                onTap: () => showSupportDialog(context),
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.description_outlined,
                gradient: AppColors.iconGrayTile,
                title: l10n?.termsOfUse ?? 'شروط الاستخدام',
                isDark: isDark,
                onTap: () => context.push('/terms'),
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.privacy_tip_outlined,
                gradient: AppColors.iconSlateTile,
                title: l10n?.privacyPolicy ?? 'سياسة الخصوصية',
                isDark: isDark,
                onTap: () => context.push('/privacy'),
              ),
              _buildProfileOptionItem(
                context,
                icon: Icons.rule_rounded,
                gradient: AppColors.iconGrayTile,
                title: l10n?.standardsAction ?? 'معايير الاستخدام',
                isDark: isDark,
                onTap: () => context.push('/standards'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ListenableBuilder(
              listenable: LogoutCoordinator.isRunning,
              builder: (context, _) => OutlinedButton(
                onPressed: LogoutCoordinator.isRunning.value
                    ? null
                    : () async {
                        // آخر جلسة؟ تحذير ساعتين قبل الخروج (لا يوقف أجهزة أخرى).
                        final proceed = await confirmProviderLastSessionLogout(
                          context,
                        );
                        if (!proceed || !context.mounted) return;
                        LogoutCoordinator().logout(
                          context: context,
                          resetProfile: () =>
                              context.read<ProfileCubit>().reset(),
                        );
                      },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.error),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: LogoutCoordinator.isRunning.value
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.error,
                        ),
                      )
                    : Text(
                        l10n?.logout ?? 'تسجيل الخروج',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.error,
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => _showDeleteAccountDialog(context),
            child: Text(
              l10n?.deleteAccount ?? 'حذف الحساب',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: AppColors.error,
              ),
            ),
          ),
          // رقم الإصدار يخص الصفحة كلها لا زر الحذف — مسافة تفصله عن أفعال
          // الحساب الحساسة حتى لا يُقرأ كجزء منها.
          const SizedBox(height: 40),
          const AppVersionLabel(),
        ],
      ),
    );
  }

  Widget _buildProfileCardGroup({
    required bool isDark,
    required List<Widget> children,
  }) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1),
      ),
      child: Column(
        children: [
          for (int i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: 62,
                endIndent: 16,
                color: borderColor,
              ),
          ],
        ],
      ),
    );
  }

  /// عنوان قسم صغير فوق كارت الإعدادات — يفصل الملف عن التطبيق عن القانوني.
  Widget _buildSectionLabel(String text, bool isDark) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 6, bottom: 8),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildProfileOptionItem(
    BuildContext context, {
    required IconData icon,
    required List<Color> gradient,
    required String title,
    required bool isDark,
    required VoidCallback onTap,
    // السهم يعني «الصف بيفتح شاشة»؛ يُخفى لصفوف التبديل والنوافذ.
    bool showArrow = true,
    // سطر توضيحي تحت العنوان للصفوف التي تحتاج سياقًا فوريًا.
    String? subtitle,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradient,
          ),
        ),
        child: Icon(icon, color: Colors.white, size: 17),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: isDark
              ? AppColors.darkTextPrimary
              : AppColors.lightTextPrimary,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
      trailing: showArrow
          ? Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )
          : null,
      onTap: onTap,
    );
  }

  Future<void> _showDeleteAccountDialog(BuildContext context) async {
    final outcome = await showAccountExitFlow(
      context,
      authService: SupabaseAuthService(),
    );
    if (outcome == null || !context.mounted) return;
    if (outcome == AccountExitOutcome.frozen) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.freezeDone ??
            'تم تجميد حسابك — نورّيك في أي وقت',
      );
    }
    context.go('/select-user-type');
  }

  void _onNavTap(int index) {
    _selectTab(index);
    if (index == 0) {
      // العودة للرئيسية = فرصة مضمونة لمزامنة الطلبات الواصلة، حتى
      // لو فات حدث Realtime أثناء وجوده في تبويب آخر.
      _loadActiveOrders(silent: true);
    }
    if (index == 1) {
      _loadProviderOrders();
    }
    if (index == 2) {
      context.read<NotificationCubit>().loadNotifications();
    }
  }

  /// شريط التنقل الجانبي للشاشات المتوسطة والكبيرة — نفس وجهات الشريط
  /// السفلي (أيقونة + نص) حتى لا يختلف التنقل بين الهاتف والتابلت.
  Widget _buildNavRail(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final unselected = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final rail = NavigationRail(
      selectedIndex: _currentIndex,
      onDestinationSelected: _onNavTap,
      labelType: NavigationRailLabelType.all,
      // الأزرار في منتصف الارتفاع الرأسي، والشريط العلوي يبقى لشريط الحالة
      // إن وُجد.
      groupAlignment: 0,
      minWidth: 88,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      indicatorColor: AppColors.orangePrimary.withValues(alpha: 0.12),
      selectedIconTheme: const IconThemeData(
        color: AppColors.orangePrimary,
      ),
      unselectedIconTheme: IconThemeData(color: unselected),
      selectedLabelTextStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.orangePrimary,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 11,
        color: unselected,
      ),
      destinations: [
        NavigationRailDestination(
          icon: const Icon(Icons.dashboard_outlined),
          selectedIcon: const Icon(Icons.dashboard_rounded),
          label: Text(l10n?.home ?? 'الرئيسية'),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.receipt_long_outlined),
          selectedIcon: const Icon(Icons.receipt_long),
          label: Text(l10n?.orders ?? 'الطلبات'),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.notifications_outlined),
          selectedIcon: const Icon(Icons.notifications_rounded),
          label: Text(l10n?.notifications ?? 'الإشعارات'),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.person_outline_rounded),
          selectedIcon: const Icon(Icons.person_rounded),
          label: Text(l10n?.myAccount ?? 'حسابي'),
        ),
      ],
    );
    // شريط الحالة المرسوم (ساعة/اتصال/بطارية) لمنظور التابلت وحده. الهاتف
    // بالعرض يتخطى حدّ ٦٠٠ عرضًا لكن أقصر ضلع فيه صغير، فالمنظور يبقى أزرار
    // تنقل فقط بلا شريط حالة يسرق ارتفاعها.
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;

    return SizedBox(
      width: 88,
      child: ColoredBox(
        color: isDark ? AppColors.darkSurface : Colors.white,
        child: Column(
          children: [
            if (isTablet) DeviceStatusStrip(isDark: isDark),
            Expanded(child: rail),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onNavTap,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.transparent,
        elevation: 0,
        selectedItemColor: AppColors.orangePrimary,
        unselectedItemColor: isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary,
        selectedLabelStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
        ),
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.dashboard_outlined),
            activeIcon: const Icon(Icons.dashboard_rounded),
            label: l10n?.home ?? 'الرئيسية',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.receipt_long_outlined),
            activeIcon: const Icon(Icons.receipt_long),
            label: l10n?.orders ?? 'الطلبات',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.notifications_outlined),
            activeIcon: const Icon(Icons.notifications_rounded),
            label: l10n?.notifications ?? 'الإشعارات',
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_outline_rounded),
            activeIcon: const Icon(Icons.person_rounded),
            label: l10n?.myAccount ?? 'حسابي',
          ),
        ],
      ),
    );
  }
}

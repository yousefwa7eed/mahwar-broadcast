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
import '../../core/auth/role_gate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/avatar_config.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/notification_model.dart';
import '../../core/models/order.dart';
import '../../core/models/order_event.dart';
import '../../core/notifications/notification_cubit.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/input_lock.dart';
import '../../core/services/location_service.dart';
import '../../core/services/order_alarm_service.dart';
import '../../core/services/order_prefetch_service.dart';
import '../../core/services/sound_effects_service.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_version_label.dart';
import '../../core/widgets/avatar_edit_badge.dart';
import '../../core/widgets/account_exit_flow.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/device_status_strip.dart';
import '../../core/widgets/exact_alarm_permission_prompt.dart';
import '../../core/widgets/grouped_card.dart';
import '../../core/widgets/notification_list_row.dart';
import '../../core/widgets/offline_view.dart';
import '../../core/widgets/order_history_card.dart';
import '../../core/widgets/profile_name_text.dart';
import '../../core/widgets/mark_all_read_button.dart';
import '../../core/widgets/skeletons.dart';
import '../../core/widgets/success_moment_overlay.dart';
import '../../core/widgets/view_all_button.dart';
import '../../core/widgets/support_dialog.dart';
import '../../l10n/app_localizations.dart';
import '../request_tracking/offer_rejection_params.dart';
import '../request_tracking/widgets/closure_complaint_sheet.dart';
import '../request_tracking/widgets/reject_offer_sheet.dart';
import 'widgets/home_header.dart';
import 'widgets/home_tour_overlay.dart';
import 'widgets/sos_emergency_banner.dart';
import 'widgets/services_grid.dart';
import 'widgets/active_order_widget.dart';
import 'widgets/how_it_works_card.dart';
import 'widgets/nearby_map_card.dart';
import 'widgets/order_result_card.dart';
import 'widgets/pending_price_revision_card.dart';
import 'widgets/provider_rating_dialog.dart';
import 'widgets/support_help_card.dart';
import '../notifications/notification_actions.dart';
import '../../core/services/owner_location_sharer.dart';
import '../../core/services/app_messenger.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key});

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen>
    with
        WidgetsBindingObserver,
        SkeletonGate<OwnerHomeScreen>,
        SingleTickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;
  int _currentIndex = 0;

  /// حركة تبديل التبويبات: نفس حركة فتح الصفحات (تلاشي + انزلاق خفيف).
  /// القيمة تبدأ ١ حتى لا تدخل الرئيسية بحركة عند أول رسم.
  late final AnimationController _tabController;
  late final CurvedAnimation _tabCurve;
  late final Animation<Offset> _tabOffset;

  List<Order> _recentOrders = [];

  /// هل اكتمل تحميل ناجح (أو وُجدت لقطة جلب مسبق)؟ يمنع مسح رسالة الفشل
  /// عند تحديث قائمة فارغة معروضة.
  bool _ordersLoaded = false;

  /// سبب فشل آخر تحميل للطلبات — null بعد أي نجاح.
  LoadFailure? _ordersFailure;
  String _addressText = '';
  bool _isLocatingAddress = false;

  /// موقع الجهاز لبطاقة الخريطة — يُجلب مرة واحدة مع العنوان.
  LatLng? _ownerLocation;
  RealtimeChannel? _ordersChannel;

  /// يجمع أحداث Realtime المتقاربة في إعادة جلب واحدة.
  Timer? _ordersReloadDebounce;

  /// يزيد عند كل عودة لتبويب الرئيسية فتعيد بطاقة الخريطة كشف الموقع ثانيتين.
  int _mapRevealTick = 0;

  /// يزيد عند وصول إشعار تعديل سعر (أو عودة من الخلفية) فتُعاد قراءة
  /// المراجعة في بطاقة تعديل السعر فوراً (بند 28).
  int _revisionNoticeTick = 0;
  StreamSubscription<NotificationModel>? _revisionNotifs;

  /// الحالة الأخيرة التي رُأيت عليها كل طلب هذا الجلسة — تُستخدم لاكتشاف
  /// انتقال الطلب إلى «مكتمل» فقط عند حدوثه فعلياً (مع بدء أول تحميل
  /// كمرجع دون تنبيه). الطلبات المكتملة القديمة من جلسات سابقة لا تُنبّه.
  final Map<String, String> _seenOrderStatuses = {};

  /// طلبات معروضة عليها نافذة التقييم هذا الجلسة لمنع التكرار.
  final Set<String> _ratingPromptedOrders = {};

  /// أحداث كل طلب نشط من `order_events` — تُعرض في بطاقة «آخر الأحداث».
  /// المفتاح هو معرّف الطلب لأن العميل قد يكون لديه طلبان نشطان معاً.
  final Map<String, List<OrderEvent>> _activeEvents = {};

  /// الطلبات التي انتهت للتو (إتمام/رفض/إلغاء) — يبقى كل منها كبطاقة نتيجة
  /// ٥ ثوانٍ قبل أن يختفي، حتى يرى العميل نتيجة المعاملة بدل اختفاء فوري.
  final List<Order> _resultOrders = [];

  /// مراسي الجولة التعريفية: بانر النجدة، شبكة الخدمات، وبطاقة الخريطة.
  final GlobalKey _sosTourKey = GlobalKey();
  final GlobalKey _servicesTourKey = GlobalKey();
  final GlobalKey _mapTourKey = GlobalKey();
  OverlayEntry? _tourEntry;
  bool _tourCheckStarted = false;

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
    // لقطة الجلب المسبق عند دخول التطبيق: تمنع انتظار الشبكة بعد الهيكل،
    // ثم يصل التحديث من الخادم في الخلفية دون إخفاء القائمة.
    final cached = OrderPrefetchService.instance.ownerOrdersFor(
      _client.auth.currentUser?.id,
    );
    if (cached != null) {
      _recentOrders = cached;
      _ordersLoaded = true;
      OwnerLocationSharer.instance.syncWithOrders(
        cached,
        userId: _client.auth.currentUser?.id,
      );
    }
    unawaited(runWithSkeleton(_loadRecentOrders));
    _subscribeToOrderChanges();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // بعد الإطار الأول: Localizations متاحة الآن، فلا ينفجر البحث عنها.
      unawaited(_loadCurrentAddress());
      final cubit = context.read<NotificationCubit>();
      cubit.loadNotifications();
      cubit.subscribeToNotifications();
      _revisionNotifs ??= cubit.incoming.listen(_onRevisionNotification);
      unawaited(_maybeStartHomeTour());
    });
  }

  /// الجولة التعريفية مرة واحدة في العمر: بعد أول إطار، وبعد أن يختفي هيكل
  /// التحميل وتُرسم العناصر الثلاثة فعلاً — لا نفتح فتحة على عنصر غير موجود.
  Future<void> _maybeStartHomeTour() async {
    if (_tourCheckStarted) return;
    _tourCheckStarted = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(HomeTourOverlay.storageKey) == true) {
        // الجولة رُئيت سابقًا — الوقت مناسب لشرح صلاحية المنبّه الدقيق
        // بهدوء بدل أن تُفتح صفحة نظام إنجليزية وسط قبول العرض لاحقًا.
        if (mounted) unawaited(maybePromptExactAlarmPermission(context));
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
          _sosTourKey.currentContext != null &&
          _servicesTourKey.currentContext != null &&
          _mapTourKey.currentContext != null) {
        _showHomeTour();
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  void _showHomeTour() {
    if (!mounted || _tourEntry != null) return;
    final l10n = AppLocalizations.of(context);
    final entry = OverlayEntry(
      builder: (_) => HomeTourOverlay(
        steps: [
          HomeTourStep(
            target: _sosTourKey,
            title: l10n?.homeTourSosTitle ?? 'نجدة فورية',
            body: l10n?.homeTourSosBody ?? '',
            inset: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          ),
          HomeTourStep(
            target: _servicesTourKey,
            title: l10n?.homeTourServicesTitle ?? 'خدمات الطوارئ',
            body: l10n?.homeTourServicesBody ?? '',
            inset: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          ),
          HomeTourStep(
            target: _mapTourKey,
            title: l10n?.homeTourMapTitle ?? 'خريطة المزوّدين',
            body: l10n?.homeTourMapBody ?? '',
            inset: const EdgeInsets.symmetric(horizontal: 20),
          ),
        ],
        onFinished: _finishHomeTour,
      ),
    );
    _tourEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  void _finishHomeTour() {
    _tourEntry?.remove();
    _tourEntry = null;
    // نُعيد الصفحة لأعلاها: الجولة انتهت عند الخريطة في الأسفل.
    final sosContext = _sosTourKey.currentContext;
    if (sosContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          sosContext,
          alignment: 0.0,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    unawaited(_markHomeTourSeen());
    // بعد انتهاء الجولة — وقت هادئ لشرح صلاحية المنبّه الدقيق.
    unawaited(maybePromptExactAlarmPermission(context));
  }

  Future<void> _markHomeTourSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(HomeTourOverlay.storageKey, true);
    } catch (_) {
      // الفشل يعني ظهورها مرة أخرى في الفتحة القادمة — مقبول.
    }
  }

  /// إشعار تعديل السعر يصل لحظياً من قناة الجلسة؛ الطلب المؤكد قد يكون
  /// موجوداً في القائمة بالفعل، وقد يصل صفّه بعد قليل — نعيد الجلب معاً.
  void _onRevisionNotification(NotificationModel notification) {
    if (!mounted) return;
    if (notification.type != 'price_change_request' &&
        notification.type != 'price_change_expired') {
      return;
    }
    setState(() => _revisionNoticeTick++);
    unawaited(_loadRecentOrders());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tourEntry?.remove();
    _tourEntry = null;
    _ordersReloadDebounce?.cancel();
    _ordersChannel?.unsubscribe();
    _revisionNotifs?.cancel();
    _tabCurve.dispose();
    _tabController.dispose();
    super.dispose();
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
  }

  /// العودة من الخلفية: Realtime **لا يعيد بثّ** الأحداث التي فاتت أثناء
  /// تعليق النظام أو انقطاع الشبكة، فنعيد الجلب من الخادم (الطلبات + الجرس)
  /// ونعيد الاشتراك الحي. أي انتقال وقع ونحن في الخلفية يُكتشف هنا فيُحدّث
  /// بطاقة الطلب النشط ويُشغّل مؤثره الصوتي.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    _resubscribeToOrderChanges();
    _loadRecentOrders();
    // قرار وقع أثناء التعليق لا يُعاد بثّه — نعيد قراءة المراجعة فوراً.
    setState(() => _revisionNoticeTick++);
    final cubit = context.read<NotificationCubit>();
    cubit.loadNotifications();
    cubit.subscribeToNotifications();
  }

  void _resubscribeToOrderChanges() {
    _ordersChannel?.unsubscribe();
    _ordersChannel = null;
    _subscribeToOrderChanges();
  }

  /// يجيب العنوان الحالي الحقيقي للجهاز ويعرضه في أعلى الصفحة.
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
          _ownerLocation = position == null
              ? null
              : LatLng(position.latitude, position.longitude);
          // تعذّر جلب أسماء العناوين: نعرض اسماً مفهوماً بدل إحداثيات خام
          // ما دام الموقع نفسه معروفاً.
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

  Future<void> _loadRecentOrders() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    // إعادة المحاولة بعد فشل تمسح رسالة الفشل فوراً.
    if (!_ordersLoaded && mounted) {
      setState(() => _ordersFailure = null);
    }

    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('car_owner_id', userId)
          .order('created_at', ascending: false)
          .limit(20);

      final orders = response.map((json) => Order.fromJson(json)).toList();
      OrderPrefetchService.instance.setOwnerOrders(userId, orders);

      // موقع العميل الحي أثناء نجدة مؤكَّدة فقط؛ يُوقف تلقائياً في أي حالة أخرى.
      OwnerLocationSharer.instance.syncWithOrders(orders, userId: userId);

      _processOrderStatusTransitions(orders);

      // منبّه الصمت المحلي لا يبقى معلّقًا لطلب انتهى أثناء غياب التطبيق: أي
      // منبّه لا يقابل طلبًا مؤكَّدًا في هذه القائمة يُلغى فورًا.
      unawaited(
        OrderAlarmService.instance.reconcile(
          orders
              .where((order) => order.status == OrderStatus.confirmed)
              .map((order) => order.id)
              .toSet(),
        ),
      );

      if (mounted) {
        setState(() {
          _recentOrders = orders;
          _ordersLoaded = true;
          _ordersFailure = null;
        });
      }

      // أحداث البطاقات النشطة تُجلب مع كل تحديث للطلبات (تأتي معها انتقالات
      // الحالة، فلا حاجة لاستقصاء منفصل). استعلام واحد لكل البطاقات بدل
      // استعلام لكل طلب على حدة.
      final activeIds = orders
          .where((order) => order.showsActiveOrderCard)
          .map((order) => order.id)
          .toList();
      if (activeIds.isNotEmpty) {
        unawaited(_loadActiveEvents(activeIds));
      }
    } catch (_) {
      final failure = await classifyLoadFailure();
      if (mounted) {
        setState(() {
          // قائمة قديمة معروضة أهم من رسالة خطأ: نُبقيها ونكتفي بالجلب
          // التالي (سحب للتحديث / عودة المقدمة).
          if (_recentOrders.isEmpty) _ordersFailure = failure;
        });
      }
    }
  }

  /// يجلب أحداث كل البطاقات النشطة باستعلام واحد (بدل استعلام لكل طلب).
  /// قبل تطبيق الـmigration الجدول غير موجود — نحوّل الخطأ بصمت ولا نعرض شيئاً.
  Future<void> _loadActiveEvents(List<String> orderIds) async {
    try {
      final response = await _client
          .from('order_events')
          .select('order_id, event, created_at')
          .inFilter('order_id', orderIds)
          .order('created_at', ascending: true);

      final grouped = <String, List<OrderEvent>>{};
      for (final row in response as List) {
        final map = Map<String, dynamic>.from(row as Map);
        final id = map['order_id'] as String?;
        if (id == null) continue;
        (grouped[id] ??= <OrderEvent>[]).add(OrderEvent.fromJson(map));
      }

      if (!mounted) return;
      setState(() {
        for (final id in orderIds) {
          _activeEvents[id] = grouped[id] ?? const <OrderEvent>[];
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          for (final id in orderIds) {
            _activeEvents.remove(id);
          }
        });
      }
    }
  }

  /// يتبّع الحالة السابقة لكل طلب، وعند ملاحظة انتقال حي إلى حالة نهائية
  /// يعرض بطاقة النتيجة ٥ ثوانٍ، ثم نافذة تقييم المزوّد عند الإتمام فقط.
  /// أول تحميل يُعتبر مرجعاً فقط — حتى لا تُنفَّذ النافذة لطلبات قديمة.
  void _processOrderStatusTransitions(List<Order> orders) {
    for (final order in orders) {
      final previous = _seenOrderStatuses[order.id];
      _seenOrderStatuses[order.id] = order.status.name;

      // انتقال حقيقي وصل من الخادم (وليس أول تحميل) → مؤثر الحالة المناسب:
      // عرض سعر وصل، تأكيد، رفض، إلغاء، أو اكتمال.
      if (previous != null && previous != order.status.name) {
        unawaited(
          SoundEffectsService.instance.playOrderStatus(order.id, order.status),
        );
      }

      if (previous == null || previous == order.status.name) continue;
      if (!order.isFinalized) continue;
      if (_resultOrders.any((result) => result.id == order.id)) continue;
      if (_ratingPromptedOrders.contains(order.id)) continue;

      // لا نُغلق البطاقة فوراً: بطاقة النتيجة تبقى ٥ ثوانٍ بعدّ تنازلي حتى
      // يرى العميل نتيجة المعاملة، وبعدها فقط ننتقل للتقييم.
      if (order.status == OrderStatus.completed) {
        _ratingPromptedOrders.add(order.id);
      }
      _showOrderResult(order);
    }
  }

  void _showOrderResult(Order order) {
    if (!mounted) return;
    setState(() {
      if (!_resultOrders.any((result) => result.id == order.id)) {
        _resultOrders.add(order);
      }
      _activeEvents.remove(order.id);
    });
  }

  /// بعد انتهاء عدّ بطاقة النتيجة: نخفيها، ثم نعرض التقييم عند الإتمام.
  void _onResultFinished(Order order) {
    if (!mounted) return;
    setState(
      () => _resultOrders.removeWhere((result) => result.id == order.id),
    );
    if (order.status == OrderStatus.completed) {
      _maybePromptRating(order);
    }
  }

  /// يعرض نافذة التقييم بعد التأكد أن الطلب لم يُقيَّم بعد وأن المالك ما زال
  /// على شاشة البيت (إن كان على شاشة التتبع، فهي تعرض التقييم بنفسها).
  Future<void> _maybePromptRating(Order order) async {
    if (!mounted) return;

    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;

    try {
      final existing = await _client
          .from('ratings')
          .select('id')
          .eq('order_id', order.id)
          .maybeSingle();
      if (existing != null) return;
    } catch (_) {
      // القراءة فشلت — نعرض النافذة على أي حال؛ إرسال التقييم نفسه محمي
      // بعملية rate_provider التي ترفض التكرار.
    }

    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (_) => ProviderRatingDialog(orderId: order.id),
      );
    });
  }

  /// إقرار العميل بكلام المزوّد من البطاقة نفسها — يُسجَّل على الخادم بوقته
  /// (write-once) ويفتح زر القبول. نفس الـRPC الذي تستخدمه شاشة التتبع.
  Future<void> _acknowledgeOffer(Order order) async {
    final l10n = AppLocalizations.of(context);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_acknowledge_provider_offer',
          params: {'p_order_id': order.id},
        ),
      );
      await _loadRecentOrders();
      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.ownerAckOfferDone ?? 'تم تسجيل موافقتك على كلام المزوّد',
          background: AppColors.success,
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  /// قبول عرض السعر مباشرة من البطاقة في البيت (RPC آمن يتحقق من هوية
  /// المالك). القبول نهائي من التطبيق — نؤكّده أولاً ونذكّر أن التراجع
  /// يكون بالتواصل مع المزوّد نفسه، مع إقرار صريح بملاحظات/صور المزوّد.
  Future<void> _acceptOffer(Order order) async {
    final l10n = AppLocalizations.of(context);
    final orderId = order.id;

    final ackLines = <String>[
      if ((order.providerNotes ?? '').trim().isNotEmpty)
        l10n?.providerOfferAckNotes ?? 'المزوّد أرسل ملاحظات مكتوبة.',
      if ((order.providerAttachments ?? const [])
          .where((url) => url.trim().isNotEmpty)
          .isNotEmpty)
        l10n?.providerOfferAckPhotos ?? 'أرسل المزوّد صورًا توضيحية مع ردّه.',
    ];
    final baseMessage =
        l10n?.acceptOfferConfirmBody ??
        'بعد القبول لا يمكن التراجع من التطبيق — لو غيّرت رأيك كلّم المزوّد ليقرر معك.';
    final message = ackLines.isEmpty
        ? baseMessage
        : '$baseMessage\n\n${ackLines.join('\n')}\n'
              '${l10n?.providerOfferAckLine ?? 'بالموافقة أنت توافق على ما أرسله المزوّد من ملاحظات وصور.'}';

    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.acceptOfferConfirmTitle ?? 'تأكيد عرض السعر؟',
      message: message,
      confirmLabel: l10n?.acceptOfferConfirmLabel ?? 'نعم، أقبل العرض',
    );
    if (confirmed != true || !mounted) return;

    try {
      await InputLock.instance.run(
        () =>
            _client.rpc('owner_accept_price', params: {'p_order_id': orderId}),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          orderId,
          OrderStatus.confirmed,
        ),
      );

      // تحديث فوري من الخادم: زر «قبول العرض» لا يبقى ظاهراً بعد نجاح
      // القبول حتى لو تأخّر/سقط حدث Realtime (وقعت فعلاً في اختبار حقيقي).
      await _loadRecentOrders();

      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.acceptOfferBindingHint ??
              'تم تأكيد العرض — للتراجع كلّم المزوّد مباشرة.',
          background: AppColors.success,
        );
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

  /// رفض عرض السعر مباشرة من البطاقة — الطلب ينتقل لـ rejected_by_owner
  /// وتختفي البطاقة (حالة نهائية) عبر التحديث الحي.
  Future<void> _rejectOffer(String orderId) async {
    final l10n = AppLocalizations.of(context);

    // الورقة هي نفسها تأكيد الرفض: السبب اختياري و«رفض بدون سبب» يمضي فورًا.
    final selection = await showRejectOfferSheet(
      context,
      title: l10n?.rejectOfferConfirmTitle ?? 'رفض عرض السعر؟',
      body:
          l10n?.rejectOfferConfirmBody ??
          'سيتم رفض عرض المزوّد وإنهاء هذا الطلب.',
    );
    if (selection == null || !mounted) return;

    try {
      await InputLock.instance.run(
        () =>
            _client.rpc('owner_reject_price', params: {'p_order_id': orderId}),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          orderId,
          OrderStatus.rejectedByOwner,
        ),
      );

      if (selection.hasReason) unawaited(_recordRejection(orderId, selection));

      // نفس سبب القبول: لا نترك البطاقة على «قيد القرار» بانتظار Realtime.
      await _loadRecentOrders();

      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.priceRejected ?? 'تم رفض عرض السعر',
          background: AppColors.error,
        );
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

  /// سبب الرفض اختياري ويُسجَّل بعد نجاح الرفض — فشله صامت ولا يُفشل الإجراء.
  Future<void> _recordRejection(
    String orderId,
    RejectOfferSelection selection,
  ) async {
    try {
      await Supabase.instance.client.rpc(
        'record_offer_rejection',
        params: buildRecordOfferRejectionParams(
          orderId: orderId,
          kind: 'offer',
          reasonCode: selection.reasonCode,
          note: selection.note,
        ),
      );
    } catch (_) {
      // لا شيء — الرفض وقع بالفعل.
    }
  }

  /// إغلاق الطلب من البطاقة مباشرة بعد أن أتمّ المزوّد الخدمة. الإغلاق نهائي
  /// على الخادم، فيمرّ أولاً على تأكيد صريح (نفس الـRPC في شاشة التتبع).
  Future<void> _confirmOrderCompletion(Order order) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.completionConfirmTitle ?? 'تأكيد إن الخدمة تمّت؟',
      message:
          l10n?.completionConfirmBody ??
          'هيتقفل الطلب بعد تأكيدك ومش هينفع ترجع عن الإغلاق.',
      confirmLabel: l10n?.completionConfirmLabel ?? 'نعم، تمّت الخدمة',
      confirmColor: AppColors.success,
    );
    if (!confirmed || !mounted) return;

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_confirm_order_completion',
          params: {'p_order_id': order.id},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          order.id,
          OrderStatus.completed,
        ),
      );
      await _loadRecentOrders();
      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.completionClosedToast ?? 'تم إغلاق الطلب بنجاح',
          background: AppColors.success,
        );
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

  /// «عندي مشكلة» من البطاقة: شكوى إلزامية تُغلق الطلب أيضاً، وتصل للإدارة
  /// فقط — نفس مسار شاشة التتبع.
  Future<void> _reportClosureProblem(Order order) async {
    final selection = await showClosureComplaintSheet(context);
    if (selection == null || !mounted) return;
    final l10n = AppLocalizations.of(context);

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_confirm_order_completion',
          params: {
            'p_order_id': order.id,
            'p_category': selection.category,
            'p_body': selection.body,
          },
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          order.id,
          OrderStatus.completed,
        ),
      );
      await _loadRecentOrders();
      if (!mounted) return;
      unawaited(
        SuccessMomentOverlay.show(
          context,
          title: l10n?.closureComplaintReceivedTitle ?? 'تم إغلاق الطلب',
          body:
              l10n?.closureComplaintReceivedBody ??
              'وصلنا بلاغك وهيتُراجع بهدوء. شكراً إنك ساعدتنا نحافظ على جودة محور.',
          icon: Icons.mark_email_read_rounded,
        ),
      );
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

  /// اشتراك حي على طلبات هذا المالك حتى يتحدّث البيت فورياً عند أي تغيير
  /// في حالة الطلب (مثل تأكيد السعر، إلغاء، اكتمال) دون انتظار فتح الصفحة.
  void _subscribeToOrderChanges() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    _ordersChannel = _client
        .channel('owner-orders-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'car_owner_id',
            value: userId,
          ),
          callback: (payload) {
            // انتقال واحد قد يصل كحدثين (سعر ثم تأكيد)؛ نجمّعهما في جلب واحد
            // بدل إعادة تحميل الرئيسية بالكامل مرتين.
            _ordersReloadDebounce?.cancel();
            _ordersReloadDebounce = Timer(const Duration(milliseconds: 600), () {
              if (mounted) unawaited(_loadRecentOrders());
            });
          },
        )
        .subscribe();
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
              _buildHomeTab(context, isDark, l10n),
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
            bottomNavigationBar: _buildBottomNav(context, isDark),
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

  Widget _buildHomeTab(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final activeOrders = _activeOrders;
    final archivedOrders = _archivedCompletionOrders;
    // بانر النجدة يفتح طلب SOS النشط إن وُجد، وإلا أحدث طلب نشط — ويشمل
    // طلبات انتظار الإغلاق المؤرشفة لأن العميل ما زال مرتبطاً بها.
    Order? bannerOrder;
    for (final order in [
      ...activeOrders,
      ...archivedOrders,
    ]) {
      if (order.isSos) {
        bannerOrder = order;
        break;
      }
    }
    bannerOrder ??= activeOrders.isNotEmpty
        ? activeOrders.first
        : (archivedOrders.isEmpty ? null : archivedOrders.first);

    // أول تحميل وسحب للتحديث: هيكل الصفحة كاملة بدل بلوكات تظهر متأخرة.
    // حدّه الزمني في SkeletonGate يضمن ظهوره حتى لو كانت البيانات جاهزة.
    if (skeletonVisible) {
      return const HomeSkeleton();
    }

    return RefreshIndicator(
      onRefresh: () => runWithSkeleton(_loadRecentOrders),
      color: AppColors.orangePrimary,
      child: SingleChildScrollView(
        // سحب التحديث يحتاج فيزياء تسمح بالتمرير دائماً، وإلا لم يظهر المؤشر
        // حين لا يملأ المحتوى الشاشة.
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HomeHeader(
              locationText: _addressText.isEmpty ? null : _addressText,
              isLocatingLocation: _isLocatingAddress,
              onLocationTap: () => _loadCurrentAddress(forceRefresh: true),
              unreadNotifications: context
                  .watch<NotificationCubit>()
                  .state
                  .unreadCount,
              onNotificationTap: () => _selectTab(2),
              role: 'car_owner',
            ),
            const SizedBox(height: 8),
            SosEmergencyBanner(
              key: _sosTourKey,
              isActive: bannerOrder != null,
              onPressed: () {
                final order = bannerOrder;
                if (order != null) {
                  // طلب قائم: البانر الأزرق يفتح متابعة الطلب نفسها بدل
                  // بدء نداء جديد (الخادم يرفض نجدة ثانية فوق طلب نشط).
                  context.push(
                    order.isSos
                        ? '/sos?orderId=${order.id}'
                        : '/request/track?orderId=${order.id}',
                  );
                  return;
                }
                context.push('/sos');
              },
            ),
            // تعديل السعر بعد الكشف: بطاقة القرار تظهر في الرئيسية فور وصول
            // الإشعار — تُخفي نفسها إن لم تكن هناك مراجعة معلّقة.
            for (final order in activeOrders.where(
              (o) => o.status == OrderStatus.confirmed,
            ))
              PendingPriceRevisionCard(
                key: ValueKey('revision-${order.id}'),
                orderId: order.id,
                currency: order.currency,
                refreshTick: _revisionNoticeTick,
              ),
            // بطاقات نتيجة المعاملة بعد الحالة النهائية — يبقى كل منها ٥
            // ثوانٍ بعدّ تنازلي بدل الاختفاء الفوري، وفيه رابط تفاصيل الطلب.
            for (final result in _resultOrders) ...[
              const SizedBox(height: 16),
              OrderResultCard(
                key: ValueKey('result-${result.id}'),
                order: result,
                onFinished: () => _onResultFinished(result),
                onOpenDetails: () => context.push(
                  result.isSos
                      ? '/sos?orderId=${result.id}'
                      : '/request/track?orderId=${result.id}',
                ),
              ),
            ],
            // بطاقات الطلبات النشطة — تظهر تلقائياً ما دام هناك طلب غير
            // نهائي وتختفي عند الإتمام/الإلغاء. النقر يفتح شاشة التتبع.
            for (final order in activeOrders) ...[
              const SizedBox(height: 16),
              ActiveOrderWidget(
                key: ValueKey('active-${order.id}'),
                order: order,
                events: _activeEvents[order.id] ?? const [],
                // نداء النجدة يبقى في شاشته الواحدة؛ الطلب العادي يفتح التتبع.
                onTap: () => context.push(
                  order.isSos
                      ? '/sos?orderId=${order.id}'
                      : '/request/track?orderId=${order.id}',
                ),
                onAccept: () => _acceptOffer(order),
                onReject: () => _rejectOffer(order.id),
                onAcknowledge: () => _acknowledgeOffer(order),
                onConfirmCompletion: () => _confirmOrderCompletion(order),
                onReportProblem: () => _reportClosureProblem(order),
              ),
            ],
            // طلبات انتظار الإغلاق بعد ساعة بلا رد تنتقل لقسم «الأرشيف» —
            // تبقى قابلة للفتح والتأكيد، لكنها لا تزحم الطلبات الجارية.
            if (archivedOrders.isNotEmpty) ...[
              const SizedBox(height: 16),
              GroupedCard(
                header: GroupedSectionHeader(
                  title: l10n?.completionArchiveTab ?? 'الأرشيف',
                  action: ViewAllButton(
                    label: l10n?.viewAll ?? 'عرض الكل',
                    onPressed: () => context.push('/orders/owner'),
                  ),
                ),
                children: [
                  for (final order in archivedOrders)
                    OrderHistoryCard(
                      order: order,
                      flat: true,
                      onTap: () => context.push(
                        order.isSos
                            ? '/sos?orderId=${order.id}'
                            : '/request/track?orderId=${order.id}',
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            ServicesGrid(
              key: _servicesTourKey,
              onServiceTap: _onServiceTap,
            ),
            const SizedBox(height: 12),
            // الخريطة تحت خدمات الطوارئ: كشف الموقع ثانيتين ثم خفوت ودعوة
            // للنقر — المدخل نفسه لخريطة المزوّدين الكاملة.
            NearbyMapCard(
              key: _mapTourKey,
              location: _ownerLocation,
              isLocating: _isLocatingAddress,
              revealTick: _mapRevealTick,
              onTap: () => context.push('/request/providers-map'),
            ),
            const SizedBox(height: 12),
            // ذيل الصفحة: شرح الخطوات ثم مدخل الدعم — محتوى هادي يمنع
            // إحساس الفراغ أسفل الخريطة بلا زحمة على الخدمات.
            const HowItWorksCard(),
            SupportHelpCard(onTap: () => showSupportDialog(context)),
            const SizedBox(height: 24),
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

    if (_recentOrders.isEmpty && _ordersFailure != null) {
      return _ordersFailure == LoadFailure.offline
          ? OfflineView(onRetry: _loadRecentOrders)
          : LoadFailedView(
              message: l10n?.ordersLoadFailed ?? 'تعذّر تحميل الطلبات',
              onRetry: _loadRecentOrders,
            );
    }

    final header = GroupedSectionHeader(
      title: l10n?.orderHistory ?? 'سجل الطلبات',
      action: ViewAllButton(
        label: l10n?.viewAll ?? 'عرض الكل',
        onPressed: () => context.push('/orders/owner'),
        playHint: _currentIndex == 1,
      ),
    );

    // صفحة ← كارت كبير ← قائمة: الكارت الواحد يحتضن الصفوف بدل بطاقة لكل طلب.
    return RefreshIndicator(
      onRefresh: () => runWithSkeleton(_loadRecentOrders),
      color: AppColors.orangePrimary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: GroupedCard(
          header: header,
          children: _recentOrders.isEmpty
              ? [
                  _buildEmptySection(
                    icon: Icons.receipt_long_rounded,
                    label: l10n?.noOrdersCurrently ?? 'لا توجد طلبات حالياً',
                    isDark: isDark,
                  ),
                ]
              : [
                  for (final order in _recentOrders)
                    OrderHistoryCard(
                      order: order,
                      flat: true,
                      onTap: () => context.push(
                        '/request/track?orderId=${order.id}',
                      ),
                    ),
                ],
        ),
      ),
    );
  }

  /// حالة الفراغ داخل كارت القائمة — أيقونة هادئة وعبارة واحدة بلا زر.
  Widget _buildEmptySection({
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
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
              child: Icon(icon, size: 30, color: secondary),
            ),
            const SizedBox(height: 14),
            Text(
              label,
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

  /// طلب جديد من شبكة الخدمات: لو فيه طلب نشط نعرض تنبيه واضح أولاً بدل فتح
  /// النموذج مباشرة. الحساب نفسه على جهاز آخر يرى الطلب النشط فوراً (Realtime)،
  /// فالجهاز التاني بيقف عند نفس التنبيه بدل ما يبعته لسيارة عليها طلب شغّال.
  Future<void> _onServiceTap(ServiceCategory service) async {
    final l10n = AppLocalizations.of(context);
    // الإغلاق ثنائي الطرف أولاً: طلب سابق ينتظر تأكيد الإغلاق يمنع أي طلب
    // جديد (الخادم يفرضه أيضًا) — نوجّه العميل للطلب المعلّق مباشرة.
    final awaiting = _recentOrders
        .where((order) => order.isAwaitingCompletion)
        .toList();
    if (awaiting.isNotEmpty) {
      final order = awaiting.first;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            l10n?.orderClosureRequiredTitle ?? 'فيه طلب لسه معلّق',
          ),
          content: Text(
            l10n?.orderClosureRequiredBody ??
                'المزوّد أتمّ خدمة طلب سابق ومستني تأكيدك للإغلاق. مش هتقدر تطلب خدمة جديدة (ولا نجدة) قبل ما تقفله.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.push(
                  order.isSos
                      ? '/sos?orderId=${order.id}'
                      : '/request/track?orderId=${order.id}',
                );
              },
              child: Text(
                l10n?.orderClosureRequiredOpen ?? 'افتح الطلب المعلّق',
              ),
            ),
          ],
        ),
      );
      return;
    }

    final active = _activeOrders;
    if (active.isEmpty) {
      context.push('/request/create?serviceId=${service.id}');
      return;
    }

    final first = active.first;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n?.activeOrderBusyTitle ?? 'عندك طلب شغّال دلوقتي'),
        content: Text(
          l10n?.activeOrderBusyBody ??
              'فيه طلب نشط على الحساب ده. تابع الطلب الحالي، أو ابدأ طلب جديد لو المشكلة في عربية تانية.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n?.activeOrderBusyFollow ?? 'متابعة الطلب'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n?.activeOrderBusyProceed ?? 'طلب جديد'),
          ),
        ],
      ),
    );
    if (!mounted || proceed == null) return;
    if (proceed) {
      context.push('/request/create?serviceId=${service.id}');
      return;
    }
    context.push(
      first.isSos
          ? '/sos?orderId=${first.id}'
          : '/request/track?orderId=${first.id}',
    );
  }

  /// الطلبات النشطة لهذا المالك (الحد الأقصى طلبان على الخادم) — تُشتق من
  /// آخر قائمة محمّلة (مرتّبة تنازلياً بالإنشاء) دون استعلام إضافي. البطاقة
  /// تظهر فقط لطلب أُرسل فعلياً لمزوّد (provider_id مسجّل) ولم يصل بعد لحالة
  /// نهائية؛ الطلب المعلّق قبل اختيار المزوّد لا يظهر لأنه لم يُرسل بعد.
  /// تحديثها الحي يأتي من اشتراك Realtime في [_subscribeToOrderChanges].
  List<Order> get _activeOrders => _recentOrders
      .where(
        (order) =>
            order.showsActiveOrderCard &&
            !(order.isAwaitingCompletion && order.isCompletionOverdue),
      )
      .toList();

  /// طلبات «بانتظار تأكيد الإغلاق» التي مرّ عليها أكثر من ساعة — تخرج من
  /// قسم الطلبات النشطة إلى قسم «الأرشيف» دون أن تفقد إجراء العميل.
  List<Order> get _archivedCompletionOrders => _recentOrders
      .where((order) => order.isAwaitingCompletion && order.isCompletionOverdue)
      .toList();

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
                  _buildEmptySection(
                    icon: Icons.notifications_off_rounded,
                    label: l10n?.noNewNotifications ?? 'لا توجد إشعارات جديدة',
                    isDark: isDark,
                  ),
                ]
              : [
                  for (final notification in state.notifications)
                    NotificationListRow(
                      notification: notification,
                      // معالج موحّد مع صفحة الإشعارات: deep link خارجي /
                      // home / طلب / إشعار عام (شاشة التفاصيل).
                      onTap: () =>
                          openNotificationFromList(context, notification),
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
          // الأفاتار الحقيقي للحساب (ويُفتح منه اختيار الصورة) بدل دائرة عامة.
          BlocBuilder<ProfileCubit, ProfileState>(
            builder: (context, state) {
              // الدور من profile فقط — بدون دور صالح لا نفتح شاشة الصورة.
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
          // أثناء تحميل الملف الشخصي نعرض شيمر مكان الاسم مع إعادة محاولة
          // عند الخطأ — لا نص مؤقت من user_metadata.
          ProfileNameText(
            emptyFallback: l10n?.myAccount ?? 'حسابي',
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
              _buildProfileOptionItem(
                context,
                icon: Icons.block_rounded,
                gradient: AppColors.iconSlateTile,
                title: l10n?.blockedProvidersTitle ?? 'المحظورون',
                isDark: isDark,
                onTap: () => context.push('/blocked-providers'),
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
                    : () => _confirmLogout(context),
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
          const SizedBox(height: 10),
          // خيار الحذف أسفل تسجيل الخروج مباشرة، بلا زر ممتلئ حتى يبقى
          // ثانوياً وبعيداً عن المسار اليومي.
          TextButton.icon(
            onPressed: LogoutCoordinator.isRunning.value
                ? null
                : () => _showDeleteAccountDialog(context),
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: AppColors.error,
            ),
            label: Text(
              l10n?.deleteAccount ?? 'حذف الحساب',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                fontWeight: FontWeight.w600,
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

  /// تسجيل الخروج لا ينفّذ بنقرة واحدة: نافذة تأكيد واحدة قبل التنفيذ، مع
  /// توضيح أن الدخول التالي يحتاج التحقق برقم الهاتف من جديد.
  Future<void> _confirmLogout(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.logoutConfirmTitle ?? 'تسجيل الخروج؟',
      message:
          l10n?.logoutConfirmBody ??
          'هتحتاج تسجّل دخول تاني بنفس رقمك لما ترجع.',
      confirmLabel: l10n?.logoutConfirmAction ?? 'تسجيل الخروج',
      cancelLabel: l10n?.cancelAction ?? 'تراجع',
    );
    if (!confirmed || !context.mounted) return;
    await LogoutCoordinator().logout(
      context: context,
      resetProfile: () => context.read<ProfileCubit>().reset(),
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

  /// عنوان قسم صغير فوق كارت الإعدادات — يفصل «الحساب» عن «الدعم والقانون».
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

  void _onNavTap(int index) {
    _selectTab(index);
    if (index == 1) {
      _loadRecentOrders();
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
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home_rounded),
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

  Widget _buildBottomNav(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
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
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home_rounded),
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

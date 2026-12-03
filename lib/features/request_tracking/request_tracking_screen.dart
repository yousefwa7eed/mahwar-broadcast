import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/auth/auth_cubit.dart';
import '../../../core/auth/home_route.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/models/notification_model.dart';
import '../../../core/models/order.dart';
import '../../../core/models/order_event.dart';
import '../../../core/models/price_revision.dart';
import '../../../core/models/provider_details.dart';
import '../../../core/notifications/notification_cubit.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/input_lock.dart';
import '../../../core/services/order_alarm_service.dart';
import '../../../core/services/provider_verification_service.dart';
import '../../../core/services/server_clock.dart';
import '../../../core/services/sound_effects_service.dart';
import '../../../core/utils/distance.dart';
import '../../../core/utils/provider_silence.dart';
import '../../../core/utils/supabase_time.dart';
import '../../../core/widgets/auto_cancel_countdown.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/navigate_to_customer_card.dart';
import '../../../core/widgets/offline_view.dart';
import '../../../core/widgets/order_report_sheet.dart';
import '../../../core/widgets/success_moment_overlay.dart';
import '../../../l10n/app_localizations.dart';
import '../price_revision/price_revision_params.dart';
import '../price_revision/widgets/owner_price_revision_card.dart';
import '../service_request/service_request_draft.dart';
import 'offer_rejection_params.dart';
import 'provider_alert_prompt_store.dart';
import 'provider_alert_service.dart';
import 'provider_alert_status.dart';
import 'widgets/closure_complaint_sheet.dart';
import 'widgets/completion_closure_cards.dart';
import 'widgets/order_activity_card.dart';
import 'widgets/order_rejection_reason_card.dart';
import 'widgets/order_status_indicator.dart';
import 'widgets/order_timeline_card.dart';
import 'widgets/provider_live_eta_card.dart';
import 'widgets/provider_offer_card.dart';
import 'widgets/provider_offline_alert_card.dart';
import 'widgets/reject_offer_sheet.dart';
import 'widgets/selected_provider_card.dart';
import 'widgets/sos_tracking_panel.dart';
import 'widgets/transaction_summary_card.dart';
import '../../core/services/app_messenger.dart';

class RequestTrackingScreen extends StatefulWidget {
  final String orderId;

  const RequestTrackingScreen({super.key, required this.orderId});

  @override
  State<RequestTrackingScreen> createState() => _RequestTrackingScreenState();
}

class _RequestTrackingScreenState extends State<RequestTrackingScreen>
    with WidgetsBindingObserver {
  final SupabaseClient _client = Supabase.instance.client;

  Order? _order;
  bool _isLoading = true;
  String? _error;

  /// سبب فشل التحميل الأول (أوفلاين/خطأ) — يحدد نوع رسالة الخطأ.
  LoadFailure? _failure;

  String? _providerName;
  String? _workshopName;
  String? _providerPhone;
  String? _providerAvatarId;
  String? _providerAvatarUrl;
  bool? _providerIsOnline;
  bool _providerVerified = false;
  double? _providerLat;
  double? _providerLng;

  // حالة التقييم لما الطلب يخلص
  int _rating = 0;
  final _ratingCommentController = TextEditingController();
  bool _isRated = false;
  bool _isSubmittingRating = false;
  bool _isLoadingRating = false;
  bool _isActing = false;

  /// لحظة إقرار العميل بكلام المزوّد في هذه الجلسة — تُسدّ فجوةً حتى يعود
  /// الصف المحدَّث من الخادم بـ owner_offer_consent_at.
  DateTime? _offerAckAt;

  RealtimeChannel? _channel;

  /// سجل تعديل السعر لهذا الطلب (إن وُجد) — مراجعة واحدة كحد أقصى.
  PriceRevision? _revision;

  /// أحداث الطلب المسجّلة على الخادم (أُرسل، اطّلع، قدّم عرضاً…) — تُقرأ
  /// إن كان جدول order_events متاحاً، وإلا تبقى البطاقة على بيانات الطلب.
  List<OrderEvent> _events = const [];

  /// تعديل السعر اللحظي (بند 28): المراجعة وقرارها يصلان كإشعار في جدول
  /// `notifications` (المنشور في Realtime أصلاً)، فنعيد قراءة المراجعة فوراً
  /// بدل استطلاع دوري كل 15 ثانية.
  StreamSubscription<NotificationModel>? _revisionNotifs;

  /// نداء النجدة لا يحتمل Realtime متأخراً أو حدثاً فائتاً (انسحاب مزوّد بعد
  /// القبول مثلاً): شبكة أمان تعيد جلب الصف كل 3 ثوانٍ ما دام النداء جارياً.
  Timer? _sosPoller;

  /// اقتراح تنبيه المزوّد الغائب: يُفحص مرة واحدة بعد 30 ثانية من إنشاء
  /// الطلب (قرار المنتج)، ويُعرض مرة واحدة لكل طلب على هذا الجهاز.
  Timer? _alertPromptTimer;
  bool _alertTimerArmed = false;
  ProviderAlertStatus? _alertStatus;
  bool _alertSending = false;
  bool _alertSent = false;

  /// آخر نقطة موقع وصلت من المزوّد على هذا الطلب (null = لم تصل أي نقطة).
  /// مرجع حساب «صمت المزوّد»: 8 دقائق تحذير، 15 دقيقة تُتيح للعميل الإلغاء.
  DateTime? _providerLastLocationAt;
  Timer? _silencePoller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadOrder();
    _subscribeToOrderChanges();
    _revisionNotifs = context
        .read<NotificationCubit>()
        .incoming
        .listen(_onRevisionNotification);
    _sosPoller = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      final order = _order;
      if (order == null || !order.isSos) return;
      if (order.status != OrderStatus.pending &&
          order.status != OrderStatus.confirmed) {
        return;
      }
      unawaited(_refreshSosOrder());
    });
    // صمت المزوّد: قراءة خفيفة لآخر نقطة موقع كل 30 ثانية أثناء التأكيد —
    // مصدر التحذير (8 دقائق) وحق الإلغاء (15 دقيقة).
    _silencePoller = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      if (_order?.status != OrderStatus.confirmed) return;
      unawaited(_refreshProviderSilence());
    });
  }

  /// تحديث خفيف لنداء النجدة: صف الطلب وحده (بلا RPC المزوّد) كل 3 ثوانٍ،
  /// فيكتفي بحالة هي الأسرع ظهوراً في الشاشة.
  Future<void> _refreshSosOrder() async {
    final previous = _order;
    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .single();
      final order = Order.fromJson(response);
      if (!mounted) return;
      if (previous != null && previous.status != order.status) {
        unawaited(
          SoundEffectsService.instance.playOrderStatus(order.id, order.status),
        );
      }
      if (order.status == OrderStatus.completed &&
          previous?.status != OrderStatus.completed) {
        await _loadRatingState();
      }
      if (mounted) setState(() => _order = order);
    } catch (_) {
      // محاولة صامتة — الإعادة بعد 3 ثوانٍ، وRealtime يغطي الحالة الفورية.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _channel?.unsubscribe();
    _alertPromptTimer?.cancel();
    _revisionNotifs?.cancel();
    _sosPoller?.cancel();
    _silencePoller?.cancel();
    _ratingCommentController.dispose();
    super.dispose();
  }

  /// العودة من الخلفية: Realtime **لا يعيد بثّ** الأحداث التي فاتت أثناء
  /// تعليق النظام أو انقطاع الشبكة، فتبقى الشاشة على حالة قديمة (رفض/قبول/
  /// إلغاء وقع والتطبيق مغلق). المرجع هو الخادم: نعيد الجلب ونعيد الاشتراك
  /// الحي، وأي انتقال فائت يُكتشف هنا فيُحدّث الشاشة ويُشغّل مؤثره.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    _channel?.unsubscribe();
    _channel = null;
    _subscribeToOrderChanges();
    _refreshFromServer();
  }

  /// إعادة الجلب من الخادم (سحب التحديث أو العودة من الخلفية).
  Future<void> _refreshFromServer() async {
    await _loadOrder();
  }

  Future<void> _loadOrder() async {
    // إعادة المحاولة من شاشة الخطأ: نعود لحالة التحميل بدل إبقاء الرسالة.
    if (_order == null && !_isLoading && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
        _failure = null;
      });
    }
    final previousStatus = _order?.status;
    try {
      final response = await _client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .single();

      final order = Order.fromJson(response);

      // بيانات المزوّد وحالة التقييم لا يعتمد عليهما رسم تفاصيل الطلب:
      // نطلقهما بالتوازي بدل سلسلة RTT قبل أول إطار. كلتاهما تُحدّث الشاشة
      // بنفسها عند وصولها.
      if (order.providerId != null) {
        unawaited(_loadProviderInfo(order.providerId!));
      }
      if (order.status == OrderStatus.completed) {
        unawaited(_loadRatingState());
      }

      if (mounted) {
        setState(() {
          _order = order;
          _isLoading = false;
          _error = null;
          _failure = null;
        });
      }

      // انتقال فاته Realtime → يُصوَّت عند اكتشافه من الخادم. أول تحميل
      // (previousStatus == null) مرجع بلا صوت، والخدمة تمنع التكرار إن كان
      // الحدث نفسه وصل حيّاً قبل لحظات.
      if (previousStatus != null && previousStatus != order.status) {
        unawaited(
          SoundEffectsService.instance.playOrderStatus(order.id, order.status),
        );
      }

      _maybeArmAlertPrompt();
      unawaited(_loadRevision());
      _syncSilenceAlarm(order);
      if (order.status == OrderStatus.confirmed) {
        unawaited(_refreshProviderSilence());
      }
      unawaited(_loadEvents());
      unawaited(_markViewedIfProvider(order));
    } catch (_) {
      final failure = await classifyLoadFailure();
      if (mounted) {
        setState(() {
          // فشل تحديث لا يمحو طلباً معروضاً: نُبقي آخر حالة نعرفها بدل شاشة
          // خطأ فارغة — المستخدم يفضّل بيانات متأخرة على لا شيء.
          if (_order == null) {
            _error =
                AppLocalizations.of(context)?.orderLoadFailed ??
                'تعذّر تحميل بيانات الطلب';
            _failure = failure;
          }
          _isLoading = false;
        });
      }
    }
  }

  /// يجيب بيانات المزوّد المرتبط بالطلب عبر RPC آمن (profiles مخفي بالـ RLS)
  bool _isOwner(Order order) =>
      _client.auth.currentUser?.id == order.carOwnerId;

  /// معرّف الخدمة في واجهة التطبيق من معرّف `service_types` في قاعدة البيانات.
  static const Map<String, String> _uiServiceIdByTypeId = {
    'crane': 'crane',
    'tire': 'tires',
    'fuel': 'fuel',
    'battery': 'battery',
    'mechanical': 'mechanic',
  };

  /// إعادة طلب بمزوّد آخر: نعبّئ المسودة من الطلب نفسه (السيارة، الموقع،
  /// الملاحظات) قبل فتح شاشة الاختيار — الإرسال من شاشة تفاصيل المزوّد يقرأ
  /// المسودة وحدها، وبلا تعبئتها كان العميل يعيد كل البيانات يدوياً.
  Future<void> _reorderWithAnotherProvider(Order order) async {
    final uiServiceId =
        _uiServiceIdByTypeId[order.serviceTypeId] ?? order.serviceTypeId;
    final vehicleId = order.vehicleId;
    if (vehicleId == null) {
      // طلب قديم بلا سيارة مرتبطة: نموذج طلب جديد بنفس المجال هو المتاح.
      context.push('/request/create?serviceId=$uiServiceId');
      return;
    }
    final userId = _client.auth.currentUser?.id;
    if (userId != null) {
      final draft = ServiceRequestDraft(
        userId: userId,
        serviceId: uiServiceId,
        serviceTypeId: order.serviceTypeId,
        latitude: order.latitude,
        longitude: order.longitude,
        vehicleId: vehicleId,
        notes: order.notes ?? '',
        autoCancel: order.autoCancel,
        imagePaths: const [],
        savedAt: DateTime.now(),
      );
      try {
        await ServiceRequestDraftStore().save(draft);
      } catch (_) {
        // فشل الحفظ لا يمنع فتح الشاشة؛ الإرسال حينها ينبّه لبيانات ناقصة.
      }
    }
    if (!mounted) return;
    context.push(
      '/request/providers?serviceId=${order.serviceTypeId}'
      '&lat=${order.latitude}&lng=${order.longitude}',
    );
  }

  /// منبّه الصمت المحلي يخص الطلب المؤكَّد وحده: أي حالة أخرى (نهائية أو
  /// عودة للانتظار) تُلغي المنبّه المعلّق كي لا يرنّ لطلب انتهى.
  void _syncSilenceAlarm(Order order) {
    if (order.status != OrderStatus.confirmed) {
      unawaited(OrderAlarmService.instance.cancel(order.id));
    }
  }

  /// أرسل المزوّد ما يستوجب إقراراً صريحاً من العميل (ملاحظات أو صور)؟
  bool _offerNeedsAck(Order order) =>
      (order.providerNotes?.trim().isNotEmpty ?? false) ||
      (order.providerAttachments?.isNotEmpty ?? false);

  bool _offerAcknowledged(Order order) =>
      _offerAckAt != null || order.ownerOfferConsentAt != null;

  /// رجوع آمن: دور الخادم أولًا (لا افتراض مالك عند غياب الطلب — كان هذا
  /// يفتح رئيسية المالك داخل حساب المزوّد)، ثم عضوية الطلب كاحتياط.
  Future<void> _handleBack() async {
    if (context.canPop()) {
      context.pop();
      return;
    }
    final cubit = context.read<AuthCubit>();
    var role = cubit.cachedRole;
    if (role == null) {
      try {
        role = await cubit.resolveCurrentRole();
      } catch (_) {
        role = null;
      }
    }
    final order = _order;
    final route = trackingBackRouteFor(
      serverRole: role,
      userId: _client.auth.currentUser?.id,
      ownerId: order?.carOwnerId,
      providerId: order?.providerId,
    );
    if (!mounted || route == null) return;
    context.go(route);
  }

  Future<void> _loadProviderInfo(String providerId) async {
    try {
      final response = await _client.rpc(
        'get_provider_details',
        params: {'p_provider_id': providerId},
      );

      final rows = response as List;
      if (rows.isNotEmpty) {
        final p = ProviderDetails.fromJson(
          Map<String, dynamic>.from(rows.first as Map),
        );
        _providerName = p.fullName.isEmpty ? p.workshopName : p.fullName;
        _workshopName = p.workshopName;
        _providerPhone = p.phoneNumber;
        _providerAvatarId = p.avatarId;
        _providerAvatarUrl = p.avatarUrl;
        _providerIsOnline = p.isOnline;
        _providerLat = p.latitude;
        _providerLng = p.longitude;
        // التوثيق بالتوازي — لا يؤخّر أول إطار، والعلامة تظهر عند وصوله.
        unawaited(
          ProviderVerificationService.instance
              .ensureLoaded([providerId])
              .then((_) {
                if (!mounted) return;
                final verified = ProviderVerificationService.instance
                    .isVerified(providerId);
                if (verified != _providerVerified) {
                  setState(() => _providerVerified = verified);
                }
              }),
        );
        // تُجلب بالتوازي مع الطلب، فأول إطار لا ينتظرها — نُحدّث عند وصولها.
        if (mounted) setState(() {});
      }
    } catch (e) {
      // لو فشل جلب بيانات المزوّد، الشاشة تكمل عادي بدون توقف
    }
  }

  /// يقرأ سجل تعديل السعر (الجدول مقفول عن العميل، والمسار الوحيد للقراءة هو
  /// get_order_price_revision). يُقرأ للطلبات المنتهية أيضاً: المسار التاريخي
  /// في «ملخّص المعاملة» يحتاج قرار المراجعة بعد الإتمام أو الانسحاب.
  Future<void> _loadRevision() async {
    try {
      final res = await _client.rpc(
        'get_order_price_revision',
        params: buildGetOrderPriceRevisionParams(orderId: widget.orderId),
      );
      final revision = PriceRevision.fromRpcResult(res);
      if (mounted) setState(() => _revision = revision);
    } catch (_) {
      // فشل القراءة لا يغيّر ما تعرضه الشاشة؛ الإشعار التالي يعيد المحاولة.
    }
  }

  /// إشعار تعديل السعر يصل لحظياً عبر الجلسة: للعميل `price_change_request`،
  /// وللمزوّد نتيجة قرار العميل. أي منها يعني أن المراجعة تغيّرت، فنعيد
  /// قراءتها وحدها بدل الاستطلاع الدوري.
  void _onRevisionNotification(NotificationModel notification) {
    if (!mounted || notification.orderId != widget.orderId) return;
    switch (notification.type) {
      case 'price_change_request':
      case 'price_change_approved':
      case 'price_change_rejected':
      case 'price_change_expired':
        unawaited(_loadRevision());
    }
  }

  /// يسجّل أن المزوّد فتح الطلب (مرة واحدة لكل جلسة شاشة). الحدث لا يُعرض
  /// للعميل أثناء الانتظار — يظهر في «آخر الأحداث» بعد رد المزوّد فقط.
  /// RPC قد لا يكون منشوراً بعد على الخادم: الفشل صامت بلا أثر.
  bool _viewMarked = false;
  Future<void> _markViewedIfProvider(Order order) async {
    if (_viewMarked) return;
    final uid = _client.auth.currentUser?.id;
    if (uid == null || order.providerId != uid) return;
    if (order.status != OrderStatus.pending &&
        order.status != OrderStatus.priced) {
      return;
    }
    _viewMarked = true;
    try {
      await _client.rpc('mark_order_viewed', params: {'p_order_id': order.id});
    } catch (_) {
      // الخادم لم يوفّر الدالة بعد — لا شيء يتغيّر في الواجهة.
    }
  }

  /// يقرأ أحداث الطلب المؤكدة (من/إلى المزوّد) ليعرض في بطاقة «آخر الأحداث»
  /// ما وقع ومتى. الجدول قد لا يكون موجوداً بعد — الفشل هنا صامت تماماً
  /// والبطاقة تعمل ببيانات الطلب وحدها.
  Future<void> _loadEvents() async {
    try {
      final rows = await _client
          .from('order_events')
          .select('event, created_at')
          .eq('order_id', widget.orderId)
          .order('created_at', ascending: true);
      final events = (rows as List)
          .map((row) => OrderEvent.fromJson(Map<String, dynamic>.from(row as Map)))
          .toList(growable: false);
      if (mounted) setState(() => _events = events);
    } catch (_) {
      // لا شيء — بطاقة الأحداث تسقط إلى البيانات المتاحة في صف الطلب.
    }
  }

  /// قرار العميل: الموافقة تحدّث سعر الطلب، والرفض يترك الطلب للمزوّد ليقرر
  /// بين الإكمال بالسعر الأصلي والانسحاب.
  Future<void> _respondRevision({required bool approve}) async {
    final revision = _revision;
    if (revision == null || _isActing) return;
    final l10n = AppLocalizations.of(context);

    RejectOfferSelection? selection;
    if (!approve) {
      selection = await showRejectOfferSheet(
        context,
        title: l10n?.priceRevisionReject ?? 'رفض السعر الجديد',
        body:
            l10n?.priceRevisionRejectedHint ??
            'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.',
      );
      if (selection == null || !mounted) return;
    }

    setState(() => _isActing = true);
    try {
      await _client.rpc(
        'owner_respond_price_change',
        params: buildOwnerRespondPriceChangeParams(
          revisionId: revision.id,
          approve: approve,
        ),
      );
      if (!approve && selection != null && selection.hasReason) {
        unawaited(_recordRejection('revision', selection));
      }
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        approve
                ? (l10n?.priceRevisionApprovedHint ??
                    'وافقت على السعر الجديد، والطلب مستمر.')
                : (l10n?.priceRevisionRejectedHint ??
                    'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.'),
        background: approve ? AppColors.success : AppColors.warning,
      );
      await Future.wait([_loadOrder(), _loadRevision()]);
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _loadRatingState() async {
    setState(() => _isLoadingRating = true);

    try {
      final response = await _client
          .from('ratings')
          .select('rating, comment')
          .eq('order_id', widget.orderId)
          .maybeSingle();

      if (mounted) {
        setState(() {
          if (response != null) {
            _isRated = true;
            _rating = (response['rating'] as num?)?.toInt() ?? 0;
          }
          _isLoadingRating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRating = false);
      }
    }
  }

  /// يسمع لأي تغيير يحصل على نفس الطلب ويحدّث الشاشة تلقائيًا
  void _subscribeToOrderChanges() {
    _channel = _client
        .channel('order-${widget.orderId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'orders',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.orderId,
          ),
          callback: (payload) async {
            final updatedOrder = Order.fromJson(payload.newRecord);

            // انتقال حقيقي في قاعدة البيانات → صوت الحالة. قد تكون شاشة بيت
            // المالك مفتوحة تحت هذه الشاشة وتستقبل نفس الحدث، والخدمة تمنع
            // تشغيل المؤثر مرتين لنفس (الطلب، الحالة).
            if (_order != null && _order!.status != updatedOrder.status) {
              unawaited(
                SoundEffectsService.instance.playOrderStatus(
                  widget.orderId,
                  updatedOrder.status,
                ),
              );
            }

            if (updatedOrder.providerId != null &&
                updatedOrder.providerId != _order?.providerId) {
              await _loadProviderInfo(updatedOrder.providerId!);
            }
            if (updatedOrder.status == OrderStatus.completed &&
                _order?.status != OrderStatus.completed) {
              await _loadRatingState();
            }

            if (mounted) {
              setState(() => _order = updatedOrder);
              _maybeArmAlertPrompt();
            }
            _syncSilenceAlarm(updatedOrder);
            // الموافقة على تعديل السعر تحدّث offered_price فتصل هنا؛ الرفض لا
            // يمسّ الطلب — ويغطيه مستمع إشعارات المراجعة.
            unawaited(_loadRevision());
          },
        )
        .subscribe();
  }

  /// يُجهّز فحص اقتراح التنبيه بعد 30 ثانية من إنشاء الطلب. لا يُسلّح إلا
  /// لطلب المالك المسند لمزوّد وما زال pending، ومرة واحدة لكل جلسة شاشة —
  /// فحص الخادم نفسه هو من يقرر الظهور (نافذة الساعتين + الحصص).
  void _maybeArmAlertPrompt() {
    if (_alertTimerArmed || !mounted) return;
    final order = _order;
    if (order == null || !_isOwner(order)) return;
    // نداء النجدة يوزّعه الخادم بنفسه على المزوّد المتاح — تنبيه «المزوّد
    // غائب» مسار مختلف تماماً ولا يخصّه.
    if (order.isSos) return;
    if (order.status != OrderStatus.pending) return;
    if ((order.providerId ?? '').isEmpty) return;

    _alertTimerArmed = true;
    final createdAt = order.createdAt;
    final elapsed = createdAt == null
        ? Duration.zero
        : ServerClock.instance.now.difference(createdAt);
    final wait = const Duration(seconds: 30) - elapsed;
    _alertPromptTimer = Timer(
      wait.isNegative ? Duration.zero : wait,
      () => unawaited(_checkProviderAlert()),
    );
  }

  /// الفحص الفعلي بعد الـ30 ثانية: هل المزوّد مسجّل خروج داخل نافذة الساعتين
  /// وهل ما زالت له حصة؟ العرض مرة واحدة لكل طلب (محليًا)، والتحقق النهائي
  /// عند الإرسال داخل Edge Function.
  Future<void> _checkProviderAlert() async {
    final order = _order;
    if (!mounted || order == null) return;
    if (!_isOwner(order) || order.status != OrderStatus.pending) return;

    if (await ProviderAlertPromptStore.instance.wasShown(order.id)) return;

    ProviderAlertStatus status;
    try {
      status = await ProviderAlertService().status(order.id);
    } catch (_) {
      return;
    }
    if (!mounted || !status.showCard) return;

    await ProviderAlertPromptStore.instance.markShown(order.id);
    if (!mounted) return;
    setState(() => _alertStatus = status);
  }

  Future<void> _sendProviderAlert() async {
    if (_alertSending || _alertSent) return;
    setState(() => _alertSending = true);

    try {
      await ProviderAlertService().send(widget.orderId);
      if (!mounted) return;
      setState(() {
        _alertSending = false;
        _alertSent = true;
      });
    } on ProviderAlertSmsException catch (e) {
      if (!mounted) return;
      setState(() {
        _alertSending = false;
        switch (e.error) {
          case ProviderAlertSendError.alreadySent:
            _alertSent = true;
          case ProviderAlertSendError.monthlyQuotaUsed:
            _alertStatus = const ProviderAlertStatus(
              isLoggedOut: true,
              canAlert: false,
              reason: ProviderAlertReason.monthlyQuotaUsed,
            );
          case ProviderAlertSendError.dailyCapReached:
            _alertStatus = const ProviderAlertStatus(
              isLoggedOut: true,
              canAlert: false,
              reason: ProviderAlertReason.dailyCapReached,
            );
          case ProviderAlertSendError.providerActive:
          case ProviderAlertSendError.orderNotPending:
            // الحالة تغيّرت على الخادم: لا معنى للاقتراح بعد الآن.
            _alertStatus = null;
          case ProviderAlertSendError.notOwner:
          case ProviderAlertSendError.unauthenticated:
          case ProviderAlertSendError.failed:
            break;
        }
      });
      if (!mounted) return;
      final message = switch (e.error) {
        ProviderAlertSendError.monthlyQuotaUsed =>
          AppLocalizations.of(context)?.providerOfflineAlertMonthlyUsed ??
              'تم استخدام رسالة التنبيه الشهرية لهذا المزوّد.',
        ProviderAlertSendError.dailyCapReached =>
          AppLocalizations.of(context)?.providerOfflineAlertDailyCap ??
              'تعذّر إرسال تنبيه إضافي الآن، حاول لاحقًا.',
        ProviderAlertSendError.alreadySent =>
          AppLocalizations.of(context)?.providerAlertSmsAlreadySent ??
              'سبق إرسال تنبيه لهذا الطلب.',
        ProviderAlertSendError.providerActive ||
        ProviderAlertSendError.orderNotPending ||
        ProviderAlertSendError.notOwner =>
          null,
        ProviderAlertSendError.unauthenticated ||
        ProviderAlertSendError.failed =>
          AppLocalizations.of(context)?.providerAlertSmsFailed ??
              'تعذّر إرسال التنبيه، حاول مرة أخرى.',
      };
      if (message != null) {
        AppMessenger.showToast(
          context,
          message,
          background: AppColors.error,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _alertSending = false);
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.providerAlertSmsFailed ??
                'تعذّر إرسال التنبيه، حاول مرة أخرى.',
        background: AppColors.error,
      );
    }
  }

  Future<void> _acceptPrice() async {
    final l10n = AppLocalizations.of(context);

    // الموافقة ملزمة ولا تراجع من التطبيق — تنبيه صريح قبل الكتابة، مع
    // إقرار بما أرسله المزوّد من ملاحظات/صور إن وُجدت.
    final order = _order;
    final ackLines = <String>[
      if ((order?.providerNotes ?? '').trim().isNotEmpty)
        l10n?.providerOfferAckNotes ?? 'المزوّد أرسل ملاحظات مكتوبة.',
      if ((order?.providerAttachments ?? const [])
          .where((url) => url.trim().isNotEmpty)
          .isNotEmpty)
        l10n?.providerOfferAckPhotos ?? 'أرسل المزوّد صورًا توضيحية مع ردّه.',
    ];
    final baseMessage =
        l10n?.acceptOfferConfirmBody ??
        'بالموافقة يصبح العرض ملزماً للطرفين، ولا يمكن التراجع عن الطلب من التطبيق. إن تغيّر رأيك كلّم المزوّد مباشرة.';
    final message = ackLines.isEmpty
        ? baseMessage
        : '$baseMessage\n\n${ackLines.join('\n')}\n'
              '${l10n?.providerOfferAckLine ?? 'بالموافقة أنت توافق على ما أرسله المزوّد من ملاحظات وصور.'}';

    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.acceptOfferConfirmTitle ?? 'تأكيد عرض السعر؟',
      message: message,
      confirmLabel: l10n?.acceptOfferConfirmLabel ?? 'نعم، أقبل العرض',
      confirmColor: AppColors.success,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isActing = true);

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_accept_price',
          params: {'p_order_id': widget.orderId},
        ),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.confirmed,
        ),
      );

      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          l10n?.acceptOfferBindingHint ??
              'تم تأكيد العرض — للتراجع كلّم المزوّد مباشرة.',
          background: AppColors.success,
        );
        // حدّث الحالة فوراً بدل انتظار Realtime — يخفي زري القبول/الرفض
        // ويحوّل البطاقة إلى بطاقة تواصل في نفس اللحظة.
        unawaited(_loadOrder());
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  /// إقرار العميل الصريح بكلام المزوّد — زر مستقل يُسجَّل على الخادم بوقته
  /// قبل السماح بقبول السعر.
  Future<void> _acknowledgeOffer() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_acknowledge_provider_offer',
          params: {'p_order_id': widget.orderId},
        ),
      );
      if (!mounted) return;
      setState(() {
        _offerAckAt = DateTime.now();
        _isActing = false;
      });
      AppMessenger.showToast(
        context,
        l10n?.ownerAckOfferDone ?? 'تم تسجيل موافقتك على كلام المزوّد',
        background: AppColors.success,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  Future<void> _rejectPrice() async {
    final l10n = AppLocalizations.of(context);

    // الورقة نفسها هي تأكيد الرفض: السبب اختياري، و«رفض بدون سبب» يكمل فورًا.
    final selection = await showRejectOfferSheet(
      context,
      title: l10n?.rejectOfferConfirmTitle ?? 'رفض عرض السعر؟',
      body:
          l10n?.rejectOfferConfirmBody ??
          'سيتم رفض عرض المزوّد وإنهاء هذا الطلب.',
    );
    if (selection == null || !mounted) return;

    setState(() => _isActing = true);

    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_reject_price',
          params: {'p_order_id': widget.orderId},
        ),
      );

      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.rejectedByOwner,
        ),
      );

      if (selection.hasReason) {
        unawaited(_recordRejection('offer', selection));
      }

      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          l10n?.priceRejected ?? 'تم رفض عرض السعر',
          background: AppColors.error,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  /// العميل يؤكد أن الخدمة تمّت → يُغلق الطلب (completed) ويظهر التقييم.
  Future<void> _confirmCompletion() async {
    final l10n = AppLocalizations.of(context);
    // الإغلاق نهائي على الخادم — لا يُغلق الطلب بنقرة واحدة عرضية.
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
    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_confirm_order_completion',
          params: {'p_order_id': widget.orderId},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.completed,
        ),
      );
      if (!mounted) return;
      setState(() => _isActing = false);
      AppMessenger.showToast(
        context,
        l10n?.completionClosedToast ?? 'تم إغلاق الطلب بنجاح',
        background: AppColors.success,
      );
      unawaited(_loadOrder());
      unawaited(_loadRatingState());
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  /// «عندي مشكلة»: شكوى إلزامية تُغلق الطلب أيضًا، وتصل لإدارة محور فقط —
  /// المزوّد لا يعرف بمحتواها قبل مراجعة الإدارة.
  Future<void> _openClosureComplaint() async {
    final selection = await showClosureComplaintSheet(context);
    if (selection == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_confirm_order_completion',
          params: {
            'p_order_id': widget.orderId,
            'p_category': selection.category,
            'p_body': selection.body,
          },
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.completed,
        ),
      );
      if (!mounted) return;
      setState(() => _isActing = false);
      unawaited(
        SuccessMomentOverlay.show(
          context,
          title: l10n?.closureComplaintReceivedTitle ?? 'تم إغلاق الطلب',
          body: l10n?.closureComplaintReceivedBody ??
              'وصلنا بلاغك وهيتُراجع بهدوء. شكراً إنك ساعدتنا نحافظ على جودة محور.',
          icon: Icons.mark_email_read_rounded,
        ),
      );
      unawaited(_loadOrder());
      unawaited(_loadRatingState());
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  /// شكوى المزوّد «تعليق إغلاق» بعد ساعة بلا رد — تُفتح بنفس ورقة البلاغ
  /// بسياق خاص يراجعها الأدمن مع زر الإغلاق الإداري.
  Future<void> _fileStallComplaint() async {
    final sent = await showOrderReportSheet(
      context,
      orderId: widget.orderId,
      reportContext: 'closure_stall',
    );
    if (sent == true && mounted) unawaited(_loadOrder());
  }

  /// يسجّل سبب الرفض بعد نجاح الرفض نفسه. تحسين اختياري: فشل التسجيل
  /// (شبكة أو هجرة لم تُطبَّق بعد) لا يجوز أن يُظهر خطأً — الرفض وقع فعلًا.
  Future<void> _recordRejection(
    String kind,
    RejectOfferSelection selection,
  ) async {
    try {
      await _client.rpc(
        'record_offer_rejection',
        params: buildRecordOfferRejectionParams(
          orderId: widget.orderId,
          kind: kind,
          reasonCode: selection.reasonCode,
          note: selection.note,
        ),
      );
    } catch (_) {
      // لا شيء — الرفض قائم بلا هذا الصف.
    }
  }

  /// آخر نقطة موقع من المزوّد. فشل القراءة (الجدول غير موجود بعد) يُقرأ
  /// كـ«لا نقطة» — وهو ما تعنيه فعلًا: لا إشارة حياة من المزوّد.
  Future<void> _refreshProviderSilence() async {
    final order = _order;
    if (order == null || order.status != OrderStatus.confirmed) return;
    DateTime? lastAt;
    try {
      final row = await _client
          .from('order_provider_locations')
          .select('updated_at')
          .eq('order_id', order.id)
          .maybeSingle();
      if (row != null) {
        lastAt = parseSupabaseTimestamp(row['updated_at']);
      }
    } catch (_) {
      // لا إشارة — نكمل بآخر قيمة معروفة.
    }
    if (!mounted) return;
    if (lastAt != _providerLastLocationAt) {
      setState(() => _providerLastLocationAt = lastAt);
    }
  }

  /// هل صمت المزوّد طويلًا بما يكفي ليحق للعميل الإلغاء دون انتظار؟
  /// يُحسب لحظياً في البناء (والمستطلع يعيد البناء كل 30 ثانية).
  bool _canCancelStalled(Order order) {
    if (!_isOwner(order) || order.status != OrderStatus.confirmed) return false;
    return ProviderSilence.allowsOwnerCancel(
      lastLocationAt: _providerLastLocationAt,
      confirmedAt: order.updatedAt,
    );
  }

  /// إلغاء طلب مؤكَّد تعطّل مزوّده (15 دقيقة بلا أي إشارة موقع). الخادم
  /// يتحقق من نفس الشرط ويرفض بـ PROVIDER_NOT_STALLED إن عاد المزوّد للعمل.
  Future<void> _cancelStalledOrder() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AppLocalizations.of(context)?.ownerCancelStalledTitle ??
              'إلغاء الطلب لعدم استجابة المزوّد؟',
        ),
        content: Text(
          AppLocalizations.of(context)?.ownerCancelStalledBody ??
              'لم يصلنا أي تحديث لموقع المزوّد منذ 15 دقيقة. بإلغاء الطلب '
                  'يُحرَّر أحد طلبيك النشطين ويُخطَر المزوّد.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(context)?.goBack ?? 'تراجع'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              AppLocalizations.of(context)?.ownerCancelStalled ??
                  'إلغاء الطلب — المزوّد لا يستجيب',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_cancel_confirmed_order',
          params: {'p_order_id': widget.orderId},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.cancelled,
        ),
      );
      if (!mounted) return;
      await _loadOrder();
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.orderCancelled ?? 'تم إلغاء الطلب',
        background: AppColors.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  /// إلغاء الطلب من طرف المالك (RPC آمن يتحقق من هوية المالك ويفرض حالة pending).
  Future<void> _cancelOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          AppLocalizations.of(context)?.cancelOrderConfirmTitle ??
              'إلغاء الطلب؟',
        ),
        content: Text(
          AppLocalizations.of(context)?.cancelOrderConfirmBody ??
              'سيتم إلغاء الطلب الحالي وإخطار المزوّد (إن تم إسناده).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(context)?.goBack ?? 'تراجع'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              AppLocalizations.of(context)?.cancelOrder ?? 'إلغاء الطلب',
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'owner_cancel_order',
          params: {'p_order_id': widget.orderId},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.cancelled,
        ),
      );
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          AppLocalizations.of(context)?.orderCancelled ?? 'تم إلغاء الطلب',
          background: AppColors.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isActing = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  /// إلغاء نداء نجدة من صفحة التتبع — عبر `sos_cancel` وحدها: تُغلق نافذة
  /// التوزيع الحالية وتُخطر المزوّد بقرار المالك، بخلاف إلغاء الطلب العادي.
  Future<void> _cancelSosCall() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.sosCancelTitle ?? 'إلغاء نداء النجدة؟',
      message: l10n?.sosCancelBody ?? 'سيتوقف البحث عن مزوّد الآن.',
      confirmLabel: l10n?.sosCancelYes ?? 'نعم، ألغِ',
      cancelLabel: l10n?.sosCancelKeep ?? 'استمرار البحث',
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isActing = true);
    try {
      await InputLock.instance.run(
        () => _client.rpc(
          'sos_cancel',
          params: {'p_order_id': widget.orderId},
        ),
      );
      unawaited(
        SoundEffectsService.instance.playOrderStatus(
          widget.orderId,
          OrderStatus.cancelled,
        ),
      );
      if (!mounted) return;
      await _loadOrder();
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.orderCancelled ?? 'تم إلغاء الطلب',
        background: AppColors.success,
      );
    } catch (e) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _isActing = false);
    }
  }

  Future<void> _callProvider() async {
    final phone = _providerPhone;
    if (phone == null || phone.isEmpty) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.providerPhoneUnavailable ??
                'رقم المزوّد غير متاح',
        background: AppColors.error,
      );
      return;
    }

    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  /// يفتح الملف العام للمزوّد — متاح للمالك من أول إسناد الطلب وحتى بعد
  /// انتهائه، فيراجع تعليقاته قبل التقييم أو بعد إتمام المعاملة.
  Future<void> _openProviderProfile() async {
    final providerId = _order?.providerId;
    if (providerId == null || providerId.isEmpty) return;
    await context.push('/provider/profile?providerId=$providerId');
  }

  /// زر «عرض ملف المزوّد» — يُعاد استخدامه في المسار الجاري وفي ملخّص
  /// المعاملة المنتهية بنفس الشكل.
  Widget _buildProviderProfileButton(AppLocalizations? l10n) {
    return Center(
      child: TextButton.icon(
        onPressed: _openProviderProfile,
        icon: const Icon(Icons.storefront_outlined, size: 17),
        label: Text(
          l10n?.openProviderProfileAction ?? 'عرض ملف المزوّد',
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Future<void> _submitRating() async {
    if (_rating == 0) {
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.selectRatingPrompt ??
                'يرجى اختيار تقييم من 1 إلى 5',
        background: AppColors.error,
      );
      return;
    }

    setState(() => _isSubmittingRating = true);

    try {
      await _client.rpc(
        'rate_provider',
        params: {
          'p_order_id': widget.orderId,
          'p_rating': _rating,
          'p_comment': _ratingCommentController.text.trim().isEmpty
              ? null
              : _ratingCommentController.text.trim(),
        },
      );

      unawaited(SoundEffectsService.instance.play(SoundEffect.ratingSubmitted));

      if (mounted) {
        setState(() {
          _isSubmittingRating = false;
          _isRated = true;
        });
        AppMessenger.showToast(
          context,
          AppLocalizations.of(context)?.ratingSubmittedThanks ??
                  'شكراً لك! تم إرسال تقييمك',
          background: AppColors.success,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmittingRating = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // نداء النجدة نافذة متابعة مستقلة: عنوان أزرق ونصوص خاصة به.
    final isSos = _order?.isSos ?? false;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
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
          onPressed: _handleBack,
        ),
        title: Text(
          isSos
              ? (AppLocalizations.of(context)?.sosTrackingTitle ??
                    'متابعة نداء النجدة')
              : (AppLocalizations.of(context)?.trackOrder ?? 'تتبع الطلب'),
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
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: isSos
                    ? AppColors.sosBlue
                    : AppColors.orangePrimary,
              ),
            )
          : _error != null
          ? _failure == LoadFailure.offline
                ? OfflineView(onRetry: _refreshFromServer)
                : LoadFailedView(
                    message: _error!,
                    onRetry: _refreshFromServer,
                  )
          : _buildContent(context, isDark),
    );
  }

  Widget _buildContent(BuildContext context, bool isDark) {
    final order = _order!;
    final l10n = AppLocalizations.of(context);
    final isSos = order.isSos;
    // نداء النجدة أزرق دائماً؛ الطلب العادي يأخذ لون مجاله (ونش/إطارات/…)
    // حتى تتوحّد لغة الألوان بين الشبكة والبطاقات وشاشة التتبع.
    final accent = isSos
        ? AppColors.sosBlue
        : AppColors.serviceAccent(order.serviceTypeId);
    final offerDistanceMeters = optionalDistanceMeters(
      order.latitude,
      order.longitude,
      _providerLat,
      _providerLng,
    );
    // انسحاب المزوّد أو إلغاء العميل للطلب يعيد العميل مباشرة إلى اختيار
    // مزوّد آخر بدل البدء من الصفر عبر الرئيسية.
    final canPickAnotherProvider =
        _isOwner(order) &&
        (order.status == OrderStatus.rejectedByProvider ||
            order.status == OrderStatus.cancelled);
    // طلب مُسند لمزوّد بعينه = أُرسل وينتظر ردّه، لا «بحث عن مزوّد».
    final sentToProvider = (order.providerId ?? '').isNotEmpty;

    return RefreshIndicator(
      onRefresh: _refreshFromServer,
      color: accent,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          children: [
            // نداء النجدة له لوحته الخاصة (حالة مباشرة + ثلاث خطوات) بدل
            // بطاقة الحالة العامة التي تتكلم عن أسعار وعروض.
            if (isSos)
              SosTrackingPanel(
                order: order,
                providerName: _providerName ?? '',
                workshopName: _workshopName ?? '',
                avatarId: _providerAvatarId,
                avatarUrl: _providerAvatarUrl,
                isVerified: _providerVerified,
                // رقم المزوّد لا يُعرض قبل القبول — نفس عقد شاشة النجدة.
                onCall: order.status == OrderStatus.confirmed &&
                        (_providerPhone ?? '').isNotEmpty
                    ? _callProvider
                    : null,
              )
            else
              OrderStatusIndicator(
                status: order.status,
                sentToProvider:
                    order.status == OrderStatus.pending && sentToProvider,
                accent: accent,
              ),
            // المزوّد المختار — أُرسل الطلب له وننتظر ردّه.
            if (!isSos &&
                order.status == OrderStatus.pending &&
                sentToProvider) ...[
              const SizedBox(height: 12),
              SelectedProviderCard(
                providerName: _providerName ?? '',
                workshopName: _workshopName ?? '',
                avatarId: _providerAvatarId,
                avatarUrl: _providerAvatarUrl,
                isOnline: _providerIsOnline,
                isVerified: _providerVerified,
                onCall: (_providerPhone ?? '').isNotEmpty ? _callProvider : null,
              ),
            ],
            // مهلة رد المزوّد (5 دقائق) — شريط تقدّم + العدّ التنازلي.
            if (!isSos &&
                order.status == OrderStatus.pending &&
                order.autoCancel &&
                order.respondDeadline != null) ...[
              const SizedBox(height: 12),
              AutoCancelCountdown(
                deadline: order.respondDeadline!,
                startedAt: order.createdAt,
              ),
            ],
            // اقتراح تنبيه المزوّد الغائب — للمالك فقط، وبعد فحص الحالة على
            // الخادم (مزوّد مسجّل خروج داخل نافذة الساعتين + الحصة).
            if (!isSos &&
                _isOwner(order) &&
                order.status == OrderStatus.pending &&
                _alertStatus != null) ...[
              const SizedBox(height: 12),
              ProviderOfflineAlertCard(
                reason: _alertStatus!.reason,
                canSend: _alertStatus!.canAlert,
                isSending: _alertSending,
                sent: _alertSent,
                onSend: _alertSending ? null : _sendProviderAlert,
                onDismiss: () => setState(() => _alertStatus = null),
              ),
            ],
            // «اللي بيحصل»: أحداث مؤكدة بتوقيتها — لا حضور لحظي للمزوّد
            // أثناء الانتظار (البطاقة نفسها تحجب حدث الاطّلاع حتى الرد).
            if (!isSos && !order.isFinalized) ...[
              const SizedBox(height: 12),
              OrderActivityCard(order: order, events: _events, accent: accent),
            ],
            const SizedBox(height: 24),

            // Provider Offer Card (تظهر لما يكون فيه سعر معروض)
            if (order.status == OrderStatus.priced &&
                order.offeredPrice != null)
              ProviderOfferCard(
                providerName: _providerName ?? '',
                workshopName: _workshopName ?? '',
                distanceMeters: offerDistanceMeters,
                price: order.offeredPrice!,
                currency: order.currency,
                estimatedMinutes: order.etaMinutes ?? 0,
                providerNotes: order.providerNotes,
                attachments: order.providerAttachments ?? const [],
                accent: accent,
                acknowledged:
                    _offerNeedsAck(order) && _offerAcknowledged(order),
                onAcknowledge: _isOwner(order) &&
                        !_isActing &&
                        _offerNeedsAck(order) &&
                        !_offerAcknowledged(order)
                    ? _acknowledgeOffer
                    : null,
                // أزرار القبول/الرفض للمالك فقط — المزوّد المشاهد لا يملك الحالة.
                onAccept: _isOwner(order) &&
                        !_isActing &&
                        (!_offerNeedsAck(order) || _offerAcknowledged(order))
                    ? _acceptPrice
                    : null,
                onReject: _isOwner(order) && !_isActing ? _rejectPrice : null,
                avatarId: _providerAvatarId,
                avatarUrl: _providerAvatarUrl,
                isVerified: _providerVerified,
              ),

            // Confirmed - Show contact options
            if ((order.status == OrderStatus.confirmed ||
                    order.status == OrderStatus.awaitingCompletion) &&
                order.offeredPrice != null)
              ProviderOfferCard(
                providerName: _providerName ?? '',
                workshopName: _workshopName ?? '',
                distanceMeters: offerDistanceMeters,
                price: order.offeredPrice!,
                currency: order.currency,
                estimatedMinutes: order.etaMinutes ?? 0,
                providerNotes: order.providerNotes,
                attachments: order.providerAttachments ?? const [],
                accent: accent,
                onCall: _callProvider,
                avatarId: _providerAvatarId,
                avatarUrl: _providerAvatarUrl,
                isVerified: _providerVerified,
              ),

            // المسافة اللحظية بين العميل والمزوّد + الوصول المتوقع حسب سرعته
            // الفعلية — للعميل فقط أثناء تنقّل المزوّد نحوه.
            if (order.status == OrderStatus.confirmed && _isOwner(order)) ...[
              const SizedBox(height: 12),
              ProviderLiveEtaCard(
                orderId: order.id,
                destinationLat: order.latitude,
                destinationLng: order.longitude,
                accent: accent,
                confirmedAt: order.updatedAt,
                providerEtaMinutes: order.etaMinutes,
                onCall: _callProvider,
              ),
              // بعد 15 دقيقة صمت كامل يصبح الإلغاء متاحاً — الخادم يفرض
              // الشرط نفسه ويرفض الإلغاء إن عاد المزوّد للعمل.
              if (_canCancelStalled(order)) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: _isActing ? null : _cancelStalledOrder,
                  icon: const Icon(
                    Icons.person_off_rounded,
                    size: 17,
                    color: AppColors.error,
                  ),
                  label: Text(
                    l10n?.ownerCancelStalled ?? 'إلغاء الطلب — المزوّد لا يستجيب',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                ),
              ],
            ],

            // ملف المزوّد متاح طوال الطلب الجاري — قبل قرار الشراء وبعده.
            if (!isSos &&
                !order.isFinalized &&
                _isOwner(order) &&
                (order.providerId ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              _buildProviderProfileButton(l10n),
            ],

            // إغلاق الطلب ثنائي الطرف: العميل هو من يُغلق بردّه، والمزوّد
            // يتابعه ويقدّم شكوى «تعليق الإغلاق» بعد ساعة بلا رد.
            if (order.status == OrderStatus.awaitingCompletion) ...[
              const SizedBox(height: 12),
              if (_isOwner(order))
                OwnerCompletionChoiceCard(
                  accent: accent,
                  isActing: _isActing,
                  onConfirm: _isActing ? null : _confirmCompletion,
                  onProblem: _isActing ? null : _openClosureComplaint,
                )
              else
                ProviderAwaitingClosureCard(
                  order: order,
                  isActing: _isActing,
                  onStallComplaint: _isActing ? null : _fileStallComplaint,
                ),
            ],

            // المزوّد وحده يحتاج التحرّك نحو العميل بعد تأكيد السعر — نقترح
            // عليه فتح الاتجاهات مباشرة بدل البحث عن العنوان يدويًا.
            if (order.status == OrderStatus.confirmed && !_isOwner(order)) ...[
              const SizedBox(height: 12),
              NavigateToCustomerCard(
                latitude: order.latitude,
                longitude: order.longitude,
              ),
            ],

            // تعديل السعر بعد الكشف: بطاقة قرار للعميل ما دامت المراجعة
            // معلّقة، ثم نص الحالة بعد الحسم. المزوّد لا يقرر هنا.
            if (_revision != null &&
                order.status == OrderStatus.confirmed) ...[
              const SizedBox(height: 16),
              OwnerPriceRevisionCard(
                revision: _revision!,
                currency: order.currency,
                isActing: _isActing,
                onApprove: _isOwner(order) && _revision!.isPending
                    ? () => _respondRevision(approve: true)
                    : null,
                onReject: _isOwner(order) && _revision!.isPending
                    ? () => _respondRevision(approve: false)
                    : null,
              ),
            ],

            // مسار الطلب الجاري — بأحداثه الحيّة بما فيها تعديل السعر بعد
            // الكشف. الطلبات المنتهية تعرض المسار داخل ملخّص المعاملة.
            if (!isSos && !order.isFinalized) ...[
              const SizedBox(height: 16),
              OrderTimelineCard(order: order, revision: _revision, accent: accent),
            ],

            // ملخّص المعاملة للطلبات المنتهية: تاريخ المعاملة، اسم المزوّد،
            // مسار الأحداث (اكتمال أو فشل مع توضيح الجهة الرافضة)، بما فيها
            // قرار تعديل السعر بعد الكشف إن جرى.
            if (!isSos && order.isFinalized) ...[
              const SizedBox(height: 24),
              TransactionSummaryCard(
                order: order,
                providerName: _providerName ?? '',
                workshopName: _workshopName ?? '',
                avatarId: _providerAvatarId,
                avatarUrl: _providerAvatarUrl,
                revision: _revision,
              ),
              // حتى بعد انتهاء الطلب يظل الملف متاحًا من نفس الملخص.
              if (_isOwner(order) &&
                  (order.providerId ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                _buildProviderProfileButton(l10n),
              ],
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: _isActing
                      ? null
                      : () => showOrderReportSheet(
                          context,
                          orderId: order.id,
                        ),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  icon: const Icon(Icons.flag_outlined, size: 17),
                  label: Text(
                    l10n?.reportOrderAction ??
                        'الإبلاغ عن مشكلة في هذا الطلب',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],

            // Completed - التقييم للمالك فقط. المزوّد يرى تقييم العميل في
            // شاشة تفاصيل الطلب الخاصة به، ولا تُعرض له واجهة تقييم بصياغة
            // موجّهة للمالك («كيف كانت تجربتك مع المزوّد؟»).
            if (order.status == OrderStatus.completed) ...[
              if (_isOwner(order)) ...[
                const SizedBox(height: 24),
                _isLoadingRating
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: CircularProgressIndicator(color: accent),
                        ),
                      )
                    : _isRated
                    ? _buildRatedCard(context, isDark)
                    : _buildRatingForm(context, isDark),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => context.go(
                    _isOwner(order) ? '/home/owner' : '/home/provider',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    l10n?.backToHome ?? 'العودة للرئيسية',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],

            // بعد الإرسال: العودة للرئيسية هي المسار المباشر لمتابعة الطلب من
            // بطاقة الطلب النشط، والإلغاء يبقى متاحاً لكن كإجراء ثانوي.
            if (order.status == OrderStatus.pending) ...[
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => context.go(
                    _isOwner(order) ? '/home/owner' : '/home/provider',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    l10n?.backToHome ?? 'العودة للرئيسية',
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              if (_isOwner(order)) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _isActing
                      ? null
                      : (isSos ? _cancelSosCall : _cancelOrder),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                  child: _isActing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.error,
                          ),
                        )
                      : Text(
                          isSos
                              ? (l10n?.sosCancelRequest ?? 'إلغاء الطلب')
                              : (l10n?.cancelOrder ?? 'إلغاء الطلب'),
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ],
            ],

            if (order.status == OrderStatus.rejectedByOwner ||
                order.status == OrderStatus.rejectedByProvider ||
                order.status == OrderStatus.cancelled) ...[
              const SizedBox(height: 40),
              // سبب الرفض يصل للمزوّد المشارك فقط، وبعد أن يقع الرفض فعلًا.
              if (order.status == OrderStatus.rejectedByOwner &&
                  !_isOwner(order))
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: OrderRejectionReasonCard(
                    orderId: order.id,
                    kind: 'offer',
                  ),
                ),
              // نداء النجدة المنتهي: الإجراء الطبيعي نداء جديد من الشاشة
              // المخصّصة، لا العودة لقائمة اختيار مزوّد عادية.
              if (isSos && order.status == OrderStatus.rejectedByProvider) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => context.push('/sos'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      l10n?.sosTrackingNewCall ?? 'أرسل نداء نجدة جديد',
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (canPickAnotherProvider && !isSos) ...[
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isActing
                        ? null
                        : () => unawaited(_reorderWithAnotherProvider(order)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      l10n?.chooseAnotherProvider ?? 'اختر مزوّداً آخر',
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () => context.go(
                    _isOwner(order) ? '/home/owner' : '/home/provider',
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        canPickAnotherProvider && !isSos ? null : accent,
                    foregroundColor:
                        canPickAnotherProvider && !isSos ? accent : Colors.white,
                    side: canPickAnotherProvider && !isSos
                        ? BorderSide(color: accent)
                        : BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    l10n?.backToHome ?? 'العودة للرئيسية',
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRatedCard(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.feedback_rounded,
            size: 40,
            color: AppColors.success,
          ),
          const SizedBox(height: 8),
          Text(
            l10n?.providerRated ?? 'تم تقييم المزوّد',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => Icon(
                i < _rating ? Icons.star_rounded : Icons.star_border_rounded,
                color: Colors.amber,
                size: 28,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingForm(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final order = _order;
    final accent = order?.isSos == true
        ? AppColors.sosBlue
        : AppColors.serviceAccent(order?.serviceTypeId);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(
              l10n?.ratingExperiencePrompt ?? 'كيف كانت تجربتك مع المزوّد؟',
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => GestureDetector(
                onTap: () => setState(() => _rating = i + 1),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    i < _rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: Colors.amber,
                    size: 40,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _ratingCommentController,
            maxLines: 3,
            decoration: InputDecoration(
              hintText:
                  l10n?.addCommentOptionalHint ?? 'أضف تعليقاً (اختياري)...',
              hintStyle: TextStyle(
                fontFamily: 'Cairo',
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              filled: true,
              fillColor: isDark
                  ? AppColors.darkSurface
                  : AppColors.lightSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
            ),
            style: TextStyle(
              fontFamily: 'Cairo',
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _isSubmittingRating ? null : _submitRating,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _isSubmittingRating
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      l10n?.submitRating ?? 'إرسال التقييم',
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

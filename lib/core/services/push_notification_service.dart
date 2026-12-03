import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth/auth_service.dart';
import '../auth/home_route.dart';
import '../auth/role_gate.dart';
import '../models/notification_model.dart';
import '../notifications/notification_cubit.dart';
import '../../l10n/app_localizations.dart';
import '../router/app_router.dart';
import 'app_messenger.dart';
import 'device_identity.dart';
import 'order_alarm_ack.dart';
import 'order_alarm_service.dart';

/// ينسّق كل ما يخص إشعارات الدفع (FCM) على مستوى التطبيق كامل:
///  - طلب إذن الإشعارات + تسجيل توكن الجهاز في `device_tokens`
///  - استقبال الرسائل مهما كانت حالة التطبيق (مفتوح/في الخلفية/مغلق)
///  - فتح صفحة تتبع الطلب مباشرة بالضغط على الإشعار
///  - مزامنة قائمة الإشعارات (الجرس) بعد استلام أي إشعار — المصدر واحد
///    (جدول notifications)، فـ push هو مجرد "تنبيه"، والقائمة دائماً صحيحة.
///
/// التسجيل صفّ لكل (حساب، جهاز) عبر RPC `register_device_token`. عند تسجيل
/// دخول حساب على الجهاز يحذف الخادم صفوف بقية الحسابات لنفس `device_id`، فلا
/// يستقبل حسابٌ سابق إشعاراته على جهاز بدّل حساباته. (المزوّد الخارج يظل
/// مغطًّى بـ SMS خلال نافذة السماح بالساعتين، وهي لا تعتمد على هذا الجدول.)
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  NotificationCubit? _cubit;
  Timer? _syncDebounce;
  bool _handlersRegistered = false;
  DateTime? _lastTokenSave;
  bool _permissionWarningShown = false;

  /// مهلة إعادة التسجيل التلقائي: كافية لتغطية العودة من الخلفية بلا نداء
  /// متكرر، وقصيرة بما يكفي لشفاء توكن حُذف من الخادم (موت التوكن).
  static const Duration _tokenSaveInterval = Duration(minutes: 5);

  /// إحداثيات أول تسجيل توكن بعد فتح التطبيق — «مكان الدخول» الذي يُرفق
  /// بإشعار الجهاز الجديد كي يراه المستخدم على الخريطة. تُجلب مرة واحدة لكل
  /// تشغيل فلا نستهلك GPS مع كل إعادة تسجيل.
  Map<String, double>? _loginLocation;
  bool _loginLocationAttempted = false;

  /// منصة الجهاز كما يقبلها قيد `device_tokens.platform`.
  static final String _platform = switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => 'web',
  };

  /// يربط الـ cubit ليتسنى تحديث القائمة عند استلام إشعار (يُنادى من main).
  void attach(NotificationCubit cubit) => _cubit = cubit;

  /// يُعرّف معالجات الرسائل مرة واحدة لمدى حياة التطبيق.
  void initialize() {
    if (_handlersRegistered) return;
    _handlersRegistered = true;

    // لا نعرض تنبيهاً نظامياً مزدوجاً — نعرض باندنا الخاص في المقدمة.
    _messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: false,
      sound: false,
    );

    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    FirebaseMessaging.onMessageOpenedApp.listen(_onMessageOpened);
    _messaging.onTokenRefresh.listen(_onTokenRefresh);
  }

  /// هل رسالة الدفع موجّهة للحساب الحالي؟
  ///
  /// الخادم يضيف `user_id` للمستقبِل في بيانات الرسالة. الرسائل القديمة (قبل
  /// إضافة الحقل) تُترك للتحقق من ملكية الإشعار في قاعدة البيانات. هذا الحارس
  /// يمنع عرض/فتح إشعار حساب آخر على جهاز بدّل حساباته — ولو كان التوكن ما
  /// زال مسجّلًا للخادم لحظة وصول الرسالة (تبديل حساب فور خروج سابق).
  static bool pushTargetsUser(
    Map<String, dynamic> data,
    String? currentUserId,
  ) {
    if (currentUserId == null) return false;
    final target = data['user_id'] as String?;
    if (target == null || target.isEmpty) {
      return true; // يُتحقق من الملكية لاحقًا
    }
    return target == currentUserId;
  }

  /// هل تأكّدت ملكية الإشعار للحساب الحالي؟ `null` يعني تعذّر الفحص (أوفلاين/
  /// فشل شبكة) — لا نفتح: التنقّل إلى شاشة قد تكون لحساب آخر أسوأ من عدم الفتح.
  @visibleForTesting
  static bool ownershipConfirmed(bool? owned) => owned == true;

  /// هل صفّ الإشعار يخص [userId]؟ null عند تعذّر القراءة.
  static Future<bool?> notificationBelongsToUser(
    String notificationId,
    String userId,
  ) async {
    try {
      final row = await Supabase.instance.client
          .from('notifications')
          .select('id')
          .eq('id', notificationId)
          .eq('user_id', userId)
          .maybeSingle();
      return row != null;
    } catch (_) {
      return null;
    }
  }

  /// يفحص إذن إشعارات النظام ويطلبه إن لم يُقرَّر بعد، وينبّه المستخدم مرة
  /// واحدة لكل جلسة عند تعطّله. بلا إذن لا يظهر أي دفع على الجهاز وإن كان
  /// التوكن سليماً والخادم أجاب `sent` — فشل صامت بالكامل من جهة المستخدم.
  Future<void> ensurePermission() async {
    try {
      var settings = await _messaging.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.notDetermined) {
        settings = await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      debugPrint(
        '[Push] notification permission: ${settings.authorizationStatus.name}',
      );
      if (settings.authorizationStatus == AuthorizationStatus.authorized &&
          _lastTokenSave == null) {
        // أول تسجيل فشل قبل الحصول على الإذن (توكن غير جاهز) — نعيده الآن
        // حتى لا يبقى جهازٌ سليم الإذن بلا توكن في الخادم.
        unawaited(saveToken());
      }
      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          !_permissionWarningShown) {
        _permissionWarningShown = true;
        _warnPermissionDenied();
      }
    } catch (e) {
      // بيئات بلا plugin (اختبارات) أو رفض نظام — لا نوقف أي تدفق.
      debugPrint('[Push] permission check failed: $e');
    }
  }

  /// تنبيه الإذن المعطّل. السياق يُقرأ لحظياً من مفتاح الرسول العام لا من
  /// سياق مُمرَّر، لأن الاستدعاء يأتي بعد فجوات async.
  void _warnPermissionDenied() {
    const fallback =
        'إشعارات النظام معطّلة — فعّلها من إعدادات التطبيق حتى تصلك تنبيهات الطلبات';
    final ctx = AppMessenger.messengerKey.currentContext;
    AppMessenger.showText(
      ctx == null
          ? fallback
          : AppLocalizations.of(ctx)?.notificationsPermissionDenied ?? fallback,
    );
  }

  /// يسجّل توكن الجهاز الحالي للحساب الحالي — يُستدعى عند الدخول دائماً
  /// (بلا مهلة) لأن تبديل الحساب على نفس الجهاز يجب أن يُسجَّل فوراً.
  ///
  /// التوكن قد يكون غير جاهز في أول تشغيل لجهاز جديد (iOS قبل استلام APNs،
  /// أو أندرويد لحظة إقلاع خدمة FCM)، فنعيد المحاولة عدة مرات بدل أن يبقى
  /// الجهاز الثاني بلا توكن وبلا إشعارات — وهو سبب «الإشعارات متوصلش
  /// على الجهاز التاني» الذي كان يُبتلع بصمت هنا.
  Future<void> saveToken() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;
      final token = await _obtainToken();
      if (token == null) {
        debugPrint(
          '[Push] getToken returned null after retries — '
          'no FCM registration on this device',
        );
        return;
      }
      await _register(token, userId);
    } catch (e) {
      // بيئات بلا firebase/Supabase (اختبارات) أو فشل شبكة: لا نوقف أي تدفق،
      // لكن لا نصمت — الصمت هنا هو ما أخفى غياب توكن المزوّد سابقاً.
      debugPrint('[Push] token save FAILED: $e');
    }
  }

  /// يجلب توكن FCM مع إعادة محاولة قصيرة عند null/الاستثناء.
  Future<String?> _obtainToken() async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final token = await _messaging.getToken();
        if (token != null && token.isNotEmpty) return token;
      } catch (e) {
        debugPrint('[Push] getToken attempt ${attempt + 1} failed: $e');
      }
      if (attempt < 2) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    return null;
  }

  /// إعادة تسجيل التوكن بمهلة [_tokenSaveInterval] — للإقلاع والعودة من
  /// الخلفية، فيشفى التوكن بعد أي حذف خارجي دون نداء عند كل تبديل تطبيق.
  Future<void> ensureTokenSaved() async {
    final last = _lastTokenSave;
    if (last != null && DateTime.now().difference(last) < _tokenSaveInterval) {
      return;
    }
    await saveToken();
  }

  /// يكتب (الحساب، الجهاز، التوكن) عبر RPC الخادم. الصف يخص هذا الحساب وحده؛
  /// لا نلمس صفوف حسابات أخرى تشترك في نفس الجهاز (منع اختطاف الإشعارات).
  /// التوكنات الميتة ينظّفها الخادم عند UNREGISTERED لا العميل.
  Future<void> _register(String token, String userId) async {
    final client = Supabase.instance.client;
    final deviceId = await DeviceIdentity.instance.get();
    // حارس الهوية: لا نربط توكن الجهاز بحساب لم يعد هو الحالي (تبديل حساب
    // أثناء النداء) — وإلّا استقبل الحساب الخاطئ إشعارات هذا الجهاز.
    if (client.auth.currentUser?.id != userId) return;
    final location = await _resolveLoginLocation();
    if (client.auth.currentUser?.id != userId) return;
    // الـ RPC upsert فهو آمن للتكرار؛ محاولة ثانية واحدة تشفي فشل شبكة عابر
    // كان يُترك بلا تسجيل حتى العودة التالية من الخلفية.
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await client.rpc(
          'register_device_token',
          params: {
            'p_token': token,
            'p_device_id': deviceId,
            'p_platform': _platform,
            'p_lat': location?['lat'],
            'p_lng': location?['lng'],
          },
        );
        // يتذكّر الجهاز لمن سُجّل توكنه: معالج منبّه الخلفية (isolate منفصل)
        // يقارن به user_id في الرسالة فلا يرنّ إشعار حساب قديم بعد تبديل
        // الحسابات قبل أن يحذف الخادم توكنه.
        unawaited(markAlarmTargetUser(userId));
        _lastTokenSave = DateTime.now();
        return;
      } catch (e) {
        if (attempt == 1) rethrow;
        debugPrint('[Push] register_device_token attempt 1 failed: $e');
        await Future<void>.delayed(const Duration(seconds: 2));
        if (client.auth.currentUser?.id != userId) return;
      }
    }
  }

  /// يلتقط موقع أول تسجيل توكن بعد فتح التطبيق لِيسجّله مع حدث «الجهاز
  /// الجديد». بلا طلب صلاحية وبمهلة قصيرة: غياب الموقع لا يجوز أن يؤخر تسجيل
  /// الجهاز أو يفتح إطار صلاحية غير متوقع بعد الدخول مباشرة.
  Future<Map<String, double>?> _resolveLoginLocation() async {
    if (_loginLocationAttempted) return _loginLocation;
    _loginLocationAttempted = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 5),
        ),
      );
      _loginLocation = {'lat': position.latitude, 'lng': position.longitude};
    } catch (_) {
      // بلا موقع يظل تسجيل الجهاز صالحاً — المكان مجرد تفصيل عرض.
    }
    return _loginLocation;
  }

  /// يعالج رسالة فُتح بها التطبيق وهو مغلق/مقتول (يُنادى بعد إقلاع الـ UI).
  Future<void> handleInitialMessage() async {
    RemoteMessage? message;
    try {
      message = await _messaging.getInitialMessage();
    } catch (_) {
      return; // بيئات بلا plugin (مثل widget tests)
    }
    if (message == null) return;
    _syncAfterPush();
    await _openFromMessage(message);
  }

  // ---------------------------------------------------------------------------
  // المعالجات
  // ---------------------------------------------------------------------------
  void _onForegroundMessage(RemoteMessage message) {
    // جهاز مشترك بين حسابين: رسالة الحساب الآخر لا تُعرض كبانر هنا إطلاقًا.
    // قد يصل التوكن فعليًا لحساب خارج الجهاز في نافذة سماح الخروج، والحارس
    // يمنع أن يقرأ مستخدمٌ الحالي تنبيهًا ليس له.
    if (!pushTargetsUser(
      message.data,
      Supabase.instance.client.auth.currentUser?.id,
    )) {
      return;
    }
    _syncAfterPush();
    final data = message.data;
    final type = data['type'] as String?;
    final orderId = data['order_id'] as String?;

    // منبّهات الطلب/النجدة صارت حمولة بيانات خالصة (لعرض النظام في الخلفية
    // لا يكفي: نحتاج full-screen intent)، فنصّها يأتي من data. وبانر خلف
    // نافذة المنبّه يكون تشويشاً — النافذة نفسها هي الإشعار.
    final title = message.notification?.title ?? (data['title'] as String?);
    final body = message.notification?.body ?? (data['body'] as String?);
    final isAlarmType = type == 'new_order' || type == 'sos_request';
    if (!isAlarmType) {
      final ctx = AppMessenger.messengerKey.currentContext;
      final l10n = ctx == null ? null : AppLocalizations.of(ctx);
      AppMessenger.showBanner(
        title: title ?? l10n?.notificationTitleDefault ?? 'إشعار جديد',
        body: body,
      );
    }

    // طلب جديد والتطبيق مفتوح: النظام لا يعرض صوت الإشعار في المقدمة، فنشعل
    // منبّهًا محليًا بقناة «طلب جديد» ونفتح نافذة الواردة. الخادم يعيد دفع
    // الرسالة كل دقيقة، وكل وصول يعيد الرنين حتى يردّ المزوّد.
    if (type == 'new_order' && orderId != null && orderId.isNotEmpty) {
      unawaited(_handleForegroundNewOrder(orderId, title, body));
    }

    if (type == 'sos_request' &&
        data['screen'] == 'sos_incoming' &&
        orderId != null &&
        orderId.isNotEmpty &&
        pushTargetsUser(data, Supabase.instance.client.auth.currentUser?.id)) {
      // التطبيق مفتوح: النظام لا يعرض إشعار FCM ولا يشغّل صوت القناة، فنرنّ
      // محليًا بصوت المنبّه قبل التنقل — وإلا يظهر النداء صامتًا في المقدمة.
      unawaited(
        OrderAlarmService.instance.ringSos(
          orderId: orderId,
          title: title,
          body: body,
        ),
      );
      final current = appRouter.routerDelegate.currentConfiguration.uri;
      if (current.path != '/sos/incoming') {
        appRouter.push('/sos/incoming?orderId=$orderId');
      }
    }
  }

  /// طلب جديد وصل والتطبيق مفتوح: صفارة + نافذة الواردة، إلا إذا كان المزوّد
  /// يكتب عرض السعر بالفعل لهذا الطلب (الرنين سيقطع كتابته بلا فائدة).
  Future<void> _handleForegroundNewOrder(
    String orderId,
    String? title,
    String? body,
  ) async {
    if (OrderAlarmService.instance.isDecisionScreenOpen(orderId)) return;
    if (await isAlarmDecisionOpen(orderId)) return;
    // المزوّد ضغط «إغلاق المنبّه» لهذا الطلب: لا رنين ولا إعادة فتح للنافذة
    // مع كل دفع دقيق من الخادم حتى يفتح تفاصيله أو ينتهي الطلب.
    if (await isAlarmMuted(orderId)) return;
    await OrderAlarmService.instance.ringNewOrder(
      orderId: orderId,
      title: title,
      body: body,
    );
    OrderAlarmService.openIncomingWindow(orderId);
  }

  void _onMessageOpened(RemoteMessage message) {
    _syncAfterPush();
    unawaited(_openFromMessage(message));
  }

  /// الوجهة الصحيحة لمسة إشعار مرتبط بطلب — جدول موحّد واحد (نفس قواعد الخادم
  /// في send-push-notification) يغطي كل أنواع الإشعارات حسب دور المستقبِل:
  ///   provider + new_order        → شاشة القبول/عرض السعر.
  ///   provider + order_confirmed  → الرئيسية (بطاقة الطلب فيها زر «إتمام الطلب»).
  ///   provider + rating_received  → صفحة الإشعارات (لا إجراء على الطلب).
  ///   provider + rejected/cancelled → شاشة التتبع (كتلة الحالة العامة).
  ///   car_owner + أي طلب          → شاشة التتبع (يقبل/يرفض السعر من نفس الشاشة).
  /// التركيبات غير المطابقة (دور/نوع غير متوقع) → شاشة التتبع بأمان.
  static String orderRouteFor({
    required String orderId,
    required String type,
    required String role,
  }) {
    // مسار النجدة الفورية له شاشتاه المستقلتان (الاستلام للمزوّد، والعميل
    // يتابع من شاشة SOS نفسها).
    if (type.startsWith('sos_')) {
      if (role == 'provider') {
        return type == 'sos_request'
            ? '/sos/incoming?orderId=$orderId'
            : '/request/track?orderId=$orderId';
      }
      return '/sos?orderId=$orderId';
    }
    if (role == 'provider') {
      switch (type) {
        case 'new_order':
          return '/request/quote?orderId=$orderId';
        case 'order_confirmed':
          return AppRole.provider.homeRoute;
        case 'rating_received':
          return '/notifications';
        case 'order_rejected':
        case 'order_cancelled':
          return '/request/track?orderId=$orderId';
      }
    }
    // السواق يرى عرضه وطلباته في رئيسيته (get_my_order_offers/get_my_driver_orders)
    // — لا يملك وصولاً مباشراً لجدول الطلبات ولا شاشة تتبع العميل.
    if (role == 'driver') {
      return AppRole.driver.homeRoute;
    }
    // car_owner (أو نوع/دور غير معروف) مع order_id ↔ شاشة التتبع بأمان.
    return '/request/track?orderId=$orderId';
  }

  /// وجهة إشعار مرتبط بطلب مع مراعاة **حالة الطلب الحالية**: أي إشعار لطلب
  /// انتهى (مكتمل/مرفوض/ملغى) يُفتح على شاشة التتبع حيث «ملخّص المعاملة»، بدل
  /// الوصول لشاشة إجراء لم يعد لها معنى (مثل «عرض السعر» بعد انتهاء المعاملة).
  /// عند تعذّر قراءة الحالة (شبكة) نتراجع للجدول الثابت [orderRouteFor].
  static Future<String> resolveOrderRoute({
    required String orderId,
    required String type,
    required String role,
  }) async {
    final route = orderRouteFor(orderId: orderId, type: type, role: role);
    // شاشات SOS تعرض حالتها النهائية بنفسها (أرقام بديلة/انسحاب)، فلا نحولها
    // إلى شاشة التتبع لمجرد أن الطلب صار نهائياً.
    if (type.startsWith('sos_')) return route;
    // السواق بلا شاشة تتبع خاصة؛ الفحص النهائي هنا يخص أطراف الطلب المباشرين.
    if (role == 'driver') return route;
    final finished = await orderIsFinalized(orderId);
    if (finished == true) {
      // الطلب انتهى — تُعرض حالة النهاية وملخّص المعاملة في شاشة التتبع لكلا
      // الطرفين، بدل شاشة إجراء (عرض سعر/بطاقة نشطة) تجاوزها الزمن.
      return '/request/track?orderId=$orderId';
    }
    return route;
  }

  /// هل الطلب وصل لحالة نهائية؟ null عند تعذّر القراءة (نتراجع بأمان للجدول).
  static Future<bool?> orderIsFinalized(String orderId) async {
    try {
      final row = await Supabase.instance.client
          .from('orders')
          .select('status')
          .eq('id', orderId)
          .maybeSingle();
      final status = row?['status'] as String?;
      if (status == null) return null;
      return status == 'completed' ||
          status == 'rejected_by_provider' ||
          status == 'rejected_by_owner' ||
          status == 'cancelled';
    } catch (_) {
      return null;
    }
  }

  Future<void> _openFromMessage(RemoteMessage message) async {
    final data = message.data;
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;
    // بلا جلسة لا معنى لأي تنقّل (شاشات الطلبات تتطلب مصادقة).
    if (currentUserId == null) return;
    if (!PushNotificationService.pushTargetsUser(data, currentUserId)) return;

    final notificationId = data['notification_id'] as String?;
    // رسالة قديمة بلا user_id: نتحقق أن الإشعار يخص الحساب الحالي قبل أي تنقّل.
    if ((data['user_id'] as String?)?.isNotEmpty != true &&
        notificationId != null &&
        notificationId.isNotEmpty) {
      final owned = await PushNotificationService.notificationBelongsToUser(
        notificationId,
        currentUserId,
      );
      if (!PushNotificationService.ownershipConfirmed(owned)) return;
    }

    final screen = data['screen'] as String?;
    final orderId = data['order_id'] as String?;
    final type = data['type'] as String?;
    final deepLink = data['deep_link'] as String?;
    final ticketId = data['ticket_id'] as String?;

    // رد الدعم على تذكرة: شاشة التذكرة مباشرةً (ticket_id يصل من الوظيفة).
    // الرسائل القديمة بلا ticket_id تكتفي بقائمة الإشعارات.
    if (type == 'support_reply') {
      if (ticketId != null && ticketId.isNotEmpty) {
        appRouter.push('/support/ticket?id=$ticketId');
        return;
      }
      appRouter.push('/notifications');
      return;
    }

    // «تسجيل دخول من جهاز جديد»: شاشة تفاصيل الحدث (الزمن والجهاز والمكان)
    // وفيها خيار إنهاء جلسة الجهاز الآخر. بلا معرّف نكتفي بقائمة الإشعارات.
    if (type == 'new_device_login') {
      if (notificationId != null && notificationId.isNotEmpty) {
        appRouter.push('/notifications/device-login?id=$notificationId');
        return;
      }
      appRouter.push('/notifications');
      return;
    }

    // إشعارات النجدة تفتح شاشات SOS مباشرة (لا صفحة تفاصيل الإشعار):
    // المزوّد يرى النداء الرنّان، والعميل يرى حالة نداءه.
    if (type != null &&
        type.startsWith('sos_') &&
        orderId != null &&
        orderId.isNotEmpty) {
      if (screen == 'sos_incoming') {
        appRouter.push('/sos/incoming?orderId=$orderId');
        return;
      }
      if (screen == 'sos') {
        appRouter.push('/sos?orderId=$orderId');
        return;
      }
    }

    // عرض إسناد للسواق (نافذة دقيقتين): نفتح رئيسية السواق مباشرةً ليراه
    // ويقبل/يرفض فورًا — صفحة تفاصيل وسيطة تأكل من المهلة القصيرة.
    if (type == 'order_offer') {
      final role = await resolveCurrentUserRole(SupabaseAuthService());
      if (role == 'driver') {
        appRouter.go(AppRole.driver.homeRoute);
        return;
      }
    }

    // 1) رسالة تحمل order_id: كل إشعارات الطلبات تفتح شاشة تفاصيل الإشعار
    //    بالمعرّف (تصميم المرحلة: زر «تفاصيل الطلب» داخل الشاشة يوجّه حسب
    //    الدور). الرسائل القديمة بلا notification_id تحتفظ بالجدول القديم.
    //    استثناءان: «طلب جديد» (الملكية تحقّقت أعلاه) يفتح شاشة السعر مباشرة —
    //    المزوّد تحت ضغط وقت الرد، وصفحة تفاصيل وسيطة تعني طلبًا ضائعًا.
    if (orderId != null && orderId.isNotEmpty) {
      if (type == 'new_order') {
        await _openActionableOrder(orderId, type, 'quote');
        return;
      }
      if (notificationId != null && notificationId.isNotEmpty) {
        await _openNotificationDetail(notificationId);
        return;
      }
      // إشعار تقييم قديم: شاشة التفاصيل كانت تعتمد على order_id داخلها.
      if (type == 'rating_received') {
        appRouter.push('/notifications');
        return;
      }
      switch (screen) {
        case 'quote':
        case 'provider_home':
          // شاشة إجرائية — قد يكون الطلب انتهى؛ نتحقق ونحوّل لشاشة التتبع
          // (ملخّص المعاملة) عند اللزوم.
          await _openActionableOrder(orderId, type, screen!);
          return;
        case 'track':
          appRouter.push('/request/track?orderId=$orderId');
          return;
        case 'notifications':
          appRouter.push('/notifications');
          return;
      }
      // 2) رسالة قديمة/غير مكتملة الحقل screen (null أو غير معروف) =>
      //    نقرر حسب دور المستقبِل ونوع الإشعار بدل افتراض شاشة العميل.
      await _openOrderByRole(orderId, type);
      return;
    }

    // إشعار حدود ساعات العمل (مزوّد): يفتح الرئيسية مباشرة عبر go() — يحلّ محل
    // الشاشات المكدّسة ولا يفتح نسخة ثانية من لوحة المزوّد.
    if (type == 'shift_started' || type == 'shift_ended') {
      _openHome();
      return;
    }

    // 3) إشعار عام (broadcast) — لا order_id، ولا screen دالّ على وجهة طلب.
    //    نعطي الأولوية للـ deep link (خارجي → متصفح، home → رئيسية حسب الدور)،
    //    وفي غيابه نفتح شاشة التفاصيل الكاملة (العنوان والنص ووقت الإرسال)
    //    بدلاً من الاكتفاء بصفحة الإشعارات.
    if (type == 'broadcast') {
      if (deepLink != null &&
          deepLink.isNotEmpty &&
          NotificationModel.isExternalLink(deepLink)) {
        NotificationModel.launchExternal(deepLink);
        return;
      }
      if (deepLink == 'home') {
        _openHome();
        return;
      }
      _openNotificationDetail(notificationId);
      return;
    }

    if (screen == 'notifications') {
      appRouter.push('/notifications');
      return;
    }
    if (deepLink != null &&
        deepLink.isNotEmpty &&
        NotificationModel.isExternalLink(deepLink)) {
      // رابط خارجي → يُفتح في المتصفح خارج التطبيق (لا تنقل داخل التطبيق).
      NotificationModel.launchExternal(deepLink);
      return;
    }
    if (deepLink == 'home') {
      _openHome();
      return;
    }
    // deep link غير محدد → نفتح صفحة الإشعارات فقط.
    appRouter.push('/notifications');
  }

  /// مسار آمن لرسالة قديمة تحمل order_id بدون screen معرّف (أو بقيمة غير
  /// معروفة): نستنتج الوجهة من الدور والنوع بنفس قاعدة مسارات القائمة، مع مراعاة
  /// حالة الطلب (الطلب المنتهي → ملخّص المعاملة في شاشة التتبع).
  Future<void> _openOrderByRole(String orderId, String? type) async {
    final role = await resolveCurrentUserRole(SupabaseAuthService());
    final route = await PushNotificationService.resolveOrderRoute(
      orderId: orderId,
      type: type ?? '',
      role: role ?? '',
    );
    appRouter.push(route);
  }

  /// شاشة إجرائية (عرض سعر / رئيسية المزوّد) لإشعار طلب — لكن إن كان الطلب قد
  /// انتهى بالفعل نحوّل لشاشة التتبع (ملخّص المعاملة) بدل فتح شاشة تجاوزها الزمن.
  Future<void> _openActionableOrder(
    String orderId,
    String? type,
    String screen,
  ) async {
    final finished = await PushNotificationService.orderIsFinalized(orderId);
    if (finished == true) {
      appRouter.push('/request/track?orderId=$orderId');
      return;
    }
    appRouter.push(
      screen == 'quote' ? '/request/quote?orderId=$orderId' : '/home/provider',
    );
  }

  /// يفتح شاشة تفاصيل الإشعار (عام أو تقييم أو مرتبط بطلب) قادمة من الـ push.
  /// نمرّر المعرّف في المسار (لا الكائن) والشاشة تجلبه بنفسها مقيّدًا بـ
  /// `user_id` الجلسة الحالية؛ هذا يغلق فتح إشعار حساب آخر على جهاز مشترك.
  /// إن تعذّر التحقق (معرف ناقص/محذوف/شبكة) لا نتنقّل.
  Future<void> _openNotificationDetail(String? notificationId) async {
    if (notificationId == null || notificationId.isEmpty) {
      appRouter.push('/notifications');
      return;
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    final owned = await PushNotificationService.notificationBelongsToUser(
      notificationId,
      userId,
    );
    if (owned != true) return;
    appRouter.push('/notification/detail?notificationId=$notificationId');
  }

  /// يفتح الرئيسية حسب دور المستخدم (إشعار عام بعمق link = home).
  Future<void> _openHome() async {
    final role = await resolveCurrentUserRole(SupabaseAuthService());
    // go() لأن الرئيسية شاشة جذرية — نتجنب تكديس نسخة فوق الشاشات الحالية.
    // بلا دور صالح لا نتنقل (بدل افتراض car_owner بصمت).
    final homeRoute = homeRouteForRole(role);
    if (homeRoute != null) appRouter.go(homeRoute);
  }

  /// مزامنة تبعاً لأي إشعار وصل — debounce بسيط لتفادي ازدحام النداءات.
  void _syncAfterPush() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 1200), () {
      _cubit?.loadNotifications();
    });
  }

  Future<void> _onTokenRefresh(String token) async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) return;
      await _register(token, userId);
    } catch (e) {
      // يُعاد التسجيل عند الإقلاع/العودة من الخلفية التالية.
      debugPrint('[Push] token refresh registration FAILED: $e');
    }
  }
}

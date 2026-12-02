import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../router/app_router.dart';
import '../utils/provider_silence.dart';
import 'native_alarm_bridge.dart';
import 'order_alarm_ack.dart';

/// منبّه محلي رنّان لصمت المزوّد — نسخة أوفلاين من تحذير العميل —
/// وقناة منبّه الطلبات الجديدة للمزوّد (الرنين الأمامي أثناء فتح التطبيق).
///
/// **منبّه الطلب الجديد على أندرويد أصلي بالكامل** (`NewOrderAlarmService`):
/// يبدأ من مستقبل FCM قبل ولادة Dart، ويشغّل الصفارة عبر MediaPlayer على
/// مسار المنبّه مع خدمة أمامية وإشعار كامل الشاشة. هنا في Dart نُبلغ الخدمة
/// متى يبدأ/يتوقف الرنين ونوجّه إطلاق الإشعار إلى الشاشة الصحيحة؛ الصوت لا
/// يعتمد على isolate قد يُقتل. مسار iOS (وما قبله) يظل كما هو: صفارة
/// audioplayers + إشعار محلي.
///
/// القاعدة الباقية: لا خدمة تعمل في الخلفية ولا استطلاع دوري ولا GPS على جهاز
/// العميل. كل نقطة موقع تصل من المزوّد تُعيد جدولة **إشعار نظام واحد** بعد
/// [ProviderSilence.localAlarm] من وقت وصولها. فلو انقطع المزوّد (تليفونه أو
/// تطبيقه أو شبكته) ولم تصل نقطة جديدة، يرنّ المنبّه على جهاز العميل حتى لو
/// كان تطبيق محور مغلقًا أو مقتولًا — وهو ما لا يقدر عليه أي مؤقّت داخل
/// التطبيق. استهلاك البطارية صفر بين النقاط: لا شيء يعمل، ويوجد AlarmManager
/// واحد معلّق على النظام.
///
/// القناة `mahwar_order_alarm` بأقصى أهمية ونوع صوت «منبّه» (لا «إشعار»)،
/// فترنّ حتى لو خُفّضت قنوات الإشعارات العادية.
class OrderAlarmService {
  OrderAlarmService._();
  static final OrderAlarmService instance = OrderAlarmService._();

  static const String channelId = 'mahwar_order_alarm';
  static const String channelName = 'تنبيه صمت المزوّد';
  static const String _channelDescription =
      'يرن لما ينقطع موقع المزوّد أثناء طلب مؤكَّد — حتى لو كان التطبيق مغلقًا.';

  /// قناة الطلبات الجديدة للمزوّد. المعرّف v2 وسوس v3 مقصودان: أندرويد
  /// لا يحدّث قناة بعد إنشائها مهما تغيّر الكود (الصوت والإعدادات مجمّدة على
  /// جهاز المستخدم)، فكل تعديل جوهري في الصوت يحتاج معرّفاً جديداً. القناتان
  /// تُنشآن أيضاً في `MahwarApplication.kt` بصوت `res/raw/mahwar_alarm.wav`
  /// المدمج — يجب أن تطابق المعرّفات الثلاثة (Kotlin + هنا + دالة الحافة).
  static const String newOrderChannelId = 'mahwar_new_order_v2';
  static const String newOrderChannelName = 'طلب جديد';

  /// قناة المنبّه كامل الشاشة (v3): معرّف جديد مقصود — قناة v2 قد تكون
  /// كُتمت/خُفّض صوتها على جهاز المزوّد منذ التجارب السابقة، والقناة الجديدة
  /// تعود لإعدادات المصنع (أقصى أهمية + صفارة المنبّه) بلا تدخّل من المستخدم.
  /// الحافة لا تعرف هذه القناة: الإشعار يبنيها العميل في الخلفية، لافتاً
  /// fullScreenIntent مثل منبّه/مكالمة حقيقية.
  static const String newOrderAlarmChannelId = 'mahwar_new_order_v3';
  static const String newOrderAlarmChannelName = 'طلب جديد — منبّه';

  /// قناة نداء النجدة.
  static const String sosChannelId = 'mahwar_sos_v3';
  static const String sosChannelName = 'نداء نجدة فوري';

  /// بادئة الحمولة تميّز منبّه الطلب الجديد (يفتح شاشة السعر) عن منبّه الصمت
  /// (يفتح شاشة التتبع) لأن كليهما يمرّ عبر نفس معالج اللمس.
  static const String _newOrderPayloadPrefix = 'new_order:';

  /// بادئة حمولة نافذة المنبّه الواردة: لمس الإشعار أو إطلاق full-screen
  /// intent يفتح نافذة بنمط المكالمة، ومنها وحدها زر «تفاصيل الطلب».
  static const String _incomingPayloadPrefix = 'incoming:';

  /// بادئة حمولة رنين النجدة — لمسه يفتح شاشة النداء الواردة.
  static const String _sosPayloadPrefix = 'sos:';

  /// حمولة الإشعار: `بادئة + معرّف الطلب + '|' + معرّف المستقبِل`.
  ///
  /// معرّف المستقبِل داخل الحمولة يجعل اللمس يتحقق من الحساب محليًا وبلا
  /// شبكة: إشعار منبّه معلّق من حساب سابق (توكن قديم لم يُحذف بعد على جهاز
  /// بدّل حساباته) لا يفتح شاشة مزوّد فوق حساب المالك الحالي. إشعارات أقدم
  /// بلا `|` تُفحص من صفّ الطلب نفسه.
  static String alarmPayload(String prefix, String orderId) {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    return uid == null ? '$prefix$orderId' : '$prefix$orderId|$uid';
  }

  /// يفكّ الحمولة إلى (معرّف الطلب، معرّف الحساب المستهدَف أو null للأقدم).
  static (String, String?) parseAlarmPayload(String payload, String prefix) {
    final rest = payload.substring(prefix.length);
    final bar = rest.indexOf('|');
    if (bar < 0) return (rest, null);
    return (rest.substring(0, bar), rest.substring(bar + 1));
  }

  /// هل المنبّه يخصّ الحساب الحالي (هو مزوّد الطلب)؟
  ///
  /// أي شك أو فشل قراءة = لا فتح ولا رنين: شاشة مزوّد فوق حساب مالك أسوأ من
  /// إغفال لمسة إشعار لا تخصّه. [allowUnassigned] لنداءات النجدة قبل إسناد
  /// وحدة (`provider_id` فارغ لا يحسم شيئًا).
  Future<bool> _alarmForCurrentUser(
    String orderId,
    String? payloadUserId, {
    required bool allowUnassigned,
  }) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return false;
    if (payloadUserId != null && payloadUserId.isNotEmpty) {
      return payloadUserId == uid;
    }
    try {
      final row = await Supabase.instance.client
          .from('orders')
          .select('provider_id')
          .eq('id', orderId)
          .maybeSingle();
      final providerId = row?['provider_id'] as String?;
      if (providerId == uid) return true;
      return allowUnassigned && providerId == null;
    } catch (_) {
      return false;
    }
  }

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _exactPermissionAsked = false;
  StreamSubscription<NativeAlarmLaunch>? _nativeLaunchSub;

  /// طلبات رنّ منبّهها أمام المستخدم الآن (لإيقافها عند الردّ).
  final Set<String> _ringingNewOrders = <String>{};

  /// طلبات شاشة قرارها مفتوحة الآن — لا نرنّ فوقها وهي بيد المزوّد.
  final Set<String> _decisionScreenOpen = <String>{};

  /// نداءات نجدة رنّ منبّهها الآن (لإيقافها عند القبول/الرفض).
  final Set<String> _ringingSos = <String>{};

  /// نداءات شاشة استلامها (sos/incoming) مفتوحة الآن.
  final Set<String> _sosDecisionScreenOpen = <String>{};

  /// إشعار أندرويد يرن مرة واحدة عند عرضه فقط — لا نغمة متكررة، وتحديثه
  /// بنفس المعرّف لا يعيد الصوت على أغلب الأجهزة. لذلك الإشعار ليس مصدر
  /// الرنين المتكرر: التطبيق نفسه يشغّل صفارة مدمجة على مسار صوت المنبّه
  /// (audioplayers + [_sirenAsset]) وتظل ترن في حلقة حتى الردّ. الإشعار
  /// يبقى **واحداً** في الدرج (زر الفتح + سجل) — إعادة نشره كل ثوانٍ كانت
  /// تظهر كرسائل متكررة، وهذا خطأ سابق أُصلح.
  static const String _sirenAsset = 'sounds/alarm_loop.wav';

  /// منبّه الطلب الجديد: مهلة ردّ المزوّد 5 دقائق، والصفارة ترن خلالها
  /// بلا انتظار إعادة دفع الخادم (وهي كل دقيقة).
  static const Duration _newOrderRingMaxDuration = Duration(minutes: 5);

  /// سقف أمان للنجدة يساوي نافذة عرض الخادم (دقيقتان) بهامش: إن أغلق المزوّد
  /// الشاشة أو نام التطبيق في الخلفية بلا استطلاع، يتوقف الرنين بدل أن يظل للأبد.
  static const Duration _sosRingMaxDuration = Duration(seconds: 130);

  /// أوامر الرنين النشطة الآن — صفارة واحدة مشتركة ترن ما دامت المجموعة
  /// غير فارغة، وتتوقف فور ردّ المزوّد أو انتهاء المهلة.
  final Set<String> _sirenOrders = <String>{};
  AudioPlayer? _siren;
  bool _sirenPlaying = false;

  /// موقّت إسكات إجباري لكل منبّه (مهلة الرد). الإشعار نفسه لا يتكرر.
  final Map<String, Timer> _newOrderStopTimers = <String, Timer>{};
  final Map<String, Timer> _sosStopTimers = <String, Timer>{};

  /// تجديد دوري لإقرار «التفاصيل مفتوحة» ما دامت شاشة العرض قائمة، فيبقى
  /// معالج FCM الخلفي صامتاً طوال الكتابة ويصمت تلقائياً لو أُغلق التطبيق.
  final Map<String, Timer> _ackRefreshTimers = <String, Timer>{};

  /// يُستدعى مرة واحدة من `main()` بعد تهيئة الربط. أي فشل منصة يُبتلع:
  /// المنبّه طبقة إضافية ولا يجوز أن يمنع الإقلاع.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_mahwar'),
          // إذن الإشعارات طُلب مسبقًا من مسار FCM؛ لا نكرر الطلب هنا.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: _onTap,
      );
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          channelId,
          channelName,
          description: _channelDescription,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[0, 800, 400, 800]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      // نفس القناة التي ينشئها MahwarApplication.kt؛ إنشاء متطابق المعرّف لا
      // يغيّر إعداداتها بعد أول إنشاء، ووجوده هنا يغطي أي مسار بلا الكود الأصلي.
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          newOrderChannelId,
          newOrderChannelName,
          importance: Importance.max,
          playSound: true,
          sound: const RawResourceAndroidNotificationSound('mahwar_alarm'),
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[0, 800, 300, 800, 300, 800]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          newOrderAlarmChannelId,
          newOrderAlarmChannelName,
          importance: Importance.max,
          playSound: true,
          sound: const RawResourceAndroidNotificationSound('mahwar_alarm'),
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[0, 800, 300, 800, 300, 800]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          sosChannelId,
          sosChannelName,
          importance: Importance.max,
          playSound: true,
          sound: const RawResourceAndroidNotificationSound('mahwar_alarm'),
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[0, 800, 300, 800, 300, 800]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
      // إطلاقات المنبّه الأصلي (إشعار/FSI) تُوجَّه من هنا. الاشتراك مرة واحدة
      // لمدى حياة الـ isolate؛ نشاط MainActivity يُعاد إنشاءه دون فقدانه.
      _nativeLaunchSub ??= NativeAlarmBridge.instance.launches.listen(
        (launch) => unawaited(_handleNativeLaunch(launch)),
      );
    } catch (e) {
      debugPrint('[OrderAlarm] init failed: $e');
    }
  }

  /// يضبط المنبّه على (وقت آخر نقطة موقع + 7 دقائق). كل نقطة جديدة تُعيد
  /// الجدولة — فوجود إشارة يعني غياب المنبّه.
  ///
  /// [signalAt] وقت النقطة كما كتبه الخادم. إن كانت المهلة فاتت أصلًا (تطبيق
  /// عاد من الخلفية متأخرًا) فلا جدولة: البطاقة تعرض التحذير فورًا.
  Future<void> arm({
    required String orderId,
    required DateTime signalAt,
    required String title,
    required String body,
  }) async {
    await init();
    final target = signalAt.toUtc().add(ProviderSilence.localAlarm);
    if (!target.isAfter(DateTime.now().toUtc())) return;
    try {
      final mode = await _scheduleMode();
      await _plugin.zonedSchedule(
        id: notificationId(orderId),
        title: title,
        body: body,
        // UTC مقصود: نريد لحظة مطلقة بعد 7 دقائق مهما كان اسم منطقة الجهاز
        // (حزمة timezone لا تعرف منطقة الجهاز بلا إضافة منفصلة).
        scheduledDate: tz.TZDateTime.from(target, tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: mode,
        payload: orderId,
      );
    } catch (e) {
      debugPrint('[OrderAlarm] arm failed: $e');
    }
  }

  /// إلغاء المنبّه (الطلب انتهى/وصل المزوّد). آمن لو لم يكن مجدولًا.
  Future<void> cancel(String orderId) async {
    await init();
    try {
      await _plugin.cancel(id: notificationId(orderId));
    } catch (e) {
      debugPrint('[OrderAlarm] cancel failed: $e');
    }
  }

  /// إلغاء منبّهات لم تعد لها طلب مؤكَّد قائم.
  ///
  /// المنبّه المعلّق في نظام التشغيل يبقى بعد إغلاق التطبيق، فلو أكمل المزوّد
  /// الطلب والعملية مقتولة لا يوجد كود يلغيه. عند أول جلب للطلبات بعد الإقلاع
  /// (أو بعد تحديث حيّ) نمسح كل منبّه لا يقابل طلبًا مؤكَّدًا ما زال في القائمة
  /// — فيقصر الخطأ على نافذة واحدة على الأكثر، بنص محايد لا يدّعي حالة.
  Future<void> reconcile(Set<String> activeConfirmedOrderIds) async {
    await init();
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final request in pending) {
        final orderId = request.payload;
        if (orderId == null || orderId.isEmpty) continue;
        if (activeConfirmedOrderIds.contains(orderId)) continue;
        await _plugin.cancel(id: request.id);
      }
    } catch (e) {
      debugPrint('[OrderAlarm] reconcile failed: $e');
    }
  }

  /// يرنّ منبّه طلب جديد. رسائل FCM والتطبيق مفتوح لا يعرضها النظام، فبدون
  /// هذا لا يسمع المزوّد الطلب إلا إذا تصفّح. الصفارة المدمجة ترن في حلقة
  /// حتى يفتح المزوّد تفاصيل الطلب أو يردّ أو تنتهي مهلة الرد (5 دقائق)،
  /// وإعادة دفع الخادم كل دقيقة لا تضيف إشعاراً (نفس المعرّف).
  ///
  /// الإشعار نفسه يحمل full-screen intent: يُفتح فوق شاشة القفل كمنبّه حقيقي
  /// (انظر [_newOrderAlarmDetails])، ووجهته نافذة [openIncomingWindow] بنمط
  /// المكالمة لا شاشة السعر مباشرة.
  Future<void> ringNewOrder({
    required String orderId,
    required String? title,
    required String? body,
  }) async {
    // المزوّد يشوف شاشة القرار أصلًا — الرنين فيها يعطّل الكتابة بلا فائدة.
    if (_decisionScreenOpen.contains(orderId)) return;
    if (_ringingNewOrders.contains(orderId)) return; // الرنين قائم بالفعل
    await init();
    _ringingNewOrders.add(orderId);
    _newOrderStopTimers[orderId] = Timer(
      _newOrderRingMaxDuration,
      () => unawaited(cancelNewOrder(orderId)),
    );
    if (NativeAlarmBridge.isSupported) {
      // الرنين والإشعار كاملان في الخدمة الأصلية (إشعار مستمر + full-screen
      // intent + صفارة MediaPlayer). لا ننشر إشعار Dart ثانياً ولا نشغّل
      // صفارة audioplayers فوقها — كان هذا مصدر الرنين المزدوج والرنين الذي
      // ينقطع مع قتل الـ isolate.
      await NativeAlarmBridge.instance.start(
        orderId: orderId,
        title: title,
        body: body,
        sos: false,
        userId: _currentUserId,
      );
      return;
    }
    unawaited(_startSiren(orderId));
    try {
      await _plugin.show(
        id: newOrderNotificationId(orderId),
        title: title ?? newOrderChannelName,
        body: body,
        notificationDetails: _newOrderAlarmDetails,
        payload: alarmPayload(_incomingPayloadPrefix, orderId),
      );
    } catch (e) {
      debugPrint('[OrderAlarm] new order ring failed: $e');
    }
  }

  /// نافذة المنبّه فُتحت (من اللمس أو من full-screen intent): نضمن أن الصفارة
  /// ترن. لا نُوقف الرنين هنا — يوقفها فقط فتح تفاصيل الطلب نفسها.
  Future<void> ensureIncomingRinging(String orderId) async {
    if (_decisionScreenOpen.contains(orderId)) return;
    if (_ringingNewOrders.contains(orderId)) {
      unawaited(_startSiren(orderId));
      return;
    }
    await ringNewOrder(orderId: orderId, title: null, body: null);
  }

  /// يفتح نافذة المنبّه الواردة إن لم تكن المعروضة بالفعل لنفس الطلب.
  static void openIncomingWindow(String orderId) {
    final uri = appRouter.routerDelegate.currentConfiguration.uri;
    if (uri.path == '/request/incoming' &&
        uri.queryParameters['orderId'] == orderId) {
      return;
    }
    appRouter.push('/request/incoming?orderId=$orderId');
  }

  /// إطلاق بارد من full-screen intent: لا callback لمس في هذه الحالة، فنقرأ
  /// تفاصيل الإطلاق ونوجّه بعد أن يحسم الإقلاع جلسته (شاشة البداية قد تعيد
  /// التوجيه وتطمس أي دفع مبكر). الصفارة تبدأ فوراً بلا انتظار التوجيه.
  Future<void> handleInitialLaunch() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await init();
    // الإطلاق البارد من المنبّه الأصلي (full-screen intent فتح التطبيق من
    // الشاشة المقفلة): بيانات الطلب محفوظة أصلياً قبل ولادة Dart.
    final nativeLaunch = await NativeAlarmBridge.instance.takeLaunchIntent();
    if (nativeLaunch != null) {
      await _handleNativeLaunch(nativeLaunch);
      return;
    }
    NotificationResponse? response;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        response = details!.notificationResponse;
      }
    } catch (e) {
      debugPrint('[OrderAlarm] launch details failed: $e');
    }
    final payload = response?.payload;
    if (payload == null || payload.isEmpty) return;
    if (payload.startsWith(_incomingPayloadPrefix)) {
      final (orderId, payloadUser) = parseAlarmPayload(
        payload,
        _incomingPayloadPrefix,
      );
      if (orderId.isEmpty) return;
      unawaited(_ringIncomingWhenOwned(orderId, payloadUser));
      return;
    }
    if (payload.startsWith(_sosPayloadPrefix)) {
      final (orderId, payloadUser) = parseAlarmPayload(
        payload,
        _sosPayloadPrefix,
      );
      if (orderId.isEmpty) return;
      unawaited(() async {
        if (!await _alarmForCurrentUser(
          orderId,
          payloadUser,
          allowUnassigned: true,
        )) {
          return;
        }
        await ringSos(orderId: orderId, title: null, body: null);
        appRouter.push('/sos/incoming?orderId=$orderId');
      }());
    }
  }

  /// إطلاق بارد من منبّه طلب: نتحقق أولاً أن الحساب الحالي هو مزوّد الطلب
  /// (إشعار معلّق من حساب سابق لا يرنّ ولا يفتح فوق حساب جديد)، ثم رنين
  /// وفتح نافذة.
  Future<void> _ringIncomingWhenOwned(
    String orderId,
    String? payloadUser,
  ) async {
    if (!await _alarmForCurrentUser(
      orderId,
      payloadUser,
      allowUnassigned: false,
    )) {
      return;
    }
    await ensureIncomingRinging(orderId);
    await _openIncomingWhenRoutable(orderId);
  }

  /// يعيد المحاولة حتى تنتهي شاشة البداية وتوجد جلسة، ثم يفتح النافذة —
  /// بحد أقصى ~10 ثوانٍ (جهاز بطيء/شبكة) ثم تبقى النافذة في مركز الإشعارات.
  Future<void> _openIncomingWhenRoutable(String orderId) async {
    for (var attempt = 0; attempt < 25; attempt++) {
      final uri = appRouter.routerDelegate.currentConfiguration.uri;
      if (uri.path == '/request/incoming') return;
      final hasSession =
          Supabase.instance.client.auth.currentSession != null;
      if (hasSession && uri.path != '/splash') {
        openIncomingWindow(orderId);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  String? get _currentUserId =>
      Supabase.instance.client.auth.currentUser?.id;

  /// إطلاق من إشعار/نافذة المنبّه الأصلي (نقر أثناء التشغيل أو إقلاع بارد):
  /// incoming → نافذة الواردة بالرنين، quote → تفاصيل الطلب (وتُسكت المنبّه)،
  /// sos_incoming → شاشة استلام النجدة.
  Future<void> _handleNativeLaunch(NativeAlarmLaunch launch) async {
    final orderId = launch.orderId;
    final isSos = launch.open == 'sos_incoming';
    debugPrint(
      '[OrderAlarm] native launch order=$orderId open=${launch.open} user=${launch.userId}',
    );
    if (!await _alarmForCurrentUser(
      orderId,
      launch.userId,
      allowUnassigned: isSos,
    )) {
      debugPrint('[OrderAlarm] launch rejected (ownership)');
      return;
    }
    switch (launch.open) {
      case 'quote':
        await cancelNewOrder(orderId);
        await _routeWhenRoutable('/request/quote?orderId=$orderId');
        break;
      case 'sos_incoming':
        await ringSos(orderId: orderId, title: null, body: null);
        await _routeWhenRoutable('/sos/incoming?orderId=$orderId');
        break;
      default:
        await ensureIncomingRinging(orderId);
        await _routeWhenRoutable('/request/incoming?orderId=$orderId');
        break;
    }
  }

  /// ينتظر انتهاء شاشة البداية وحسم الجلسة ثم ينتقل — حتى لا يطمس تحويل
  /// الإقلاع أي وجهة وصلت مبكراً من المنبّه.
  Future<void> _routeWhenRoutable(String location) async {
    final path = Uri.parse(location).path;
    for (var attempt = 0; attempt < 25; attempt++) {
      final uri = appRouter.routerDelegate.currentConfiguration.uri;
      if (uri.path == path) return;
      final hasSession = Supabase.instance.client.auth.currentSession != null;
      if (hasSession && uri.path != '/splash') {
        appRouter.push(location);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  /// هل شاشة قرار هذا الطلب مفتوحة الآن أمام المزوّد؟
  bool isDecisionScreenOpen(String orderId) =>
      _decisionScreenOpen.contains(orderId);

  /// شاشة قرار الطلب فُتحت: أوقف الرنين واكتمه ما دامت مفتوحة. عند الخروج
  /// بلا ردّ يعود الرنين مع أول إعادة دفع من الخادم (الطلب ما زال pending).
  ///
  /// الإقرار يُخزَّن أيضاً ليراه معالج FCM الخلفي (isolate منفصل): بلا هذا كان
  /// كل إعادة دفع ستفتح النافذة/ترنّ فوق المزوّد وهو يكتب السعر. يُجدَّد كل
  /// ٤٥ ثانية ما دامت الشاشة مفتوحة، فإذا مات التطبيق توقف التجديد وعاد
  /// المنبّه من الدفعة التالية.
  Future<void> openDecisionScreen(String orderId) async {
    _decisionScreenOpen.add(orderId);
    unawaited(markAlarmDecisionOpened(orderId));
    // فتح التفاصيل يمسح كتم «إغلاق المنبّه»: لو عاد الطلب بانتظار ردّ بعد
    // انقطاع، يستحق الرنين من جديد.
    unawaited(clearAlarmMuted(orderId));
    _ackRefreshTimers[orderId]?.cancel();
    _ackRefreshTimers[orderId] = Timer.periodic(
      const Duration(seconds: 45),
      (_) => unawaited(markAlarmDecisionOpened(orderId)),
    );
    await cancelNewOrder(orderId);
  }

  void closeDecisionScreen(String orderId) {
    _decisionScreenOpen.remove(orderId);
    _ackRefreshTimers.remove(orderId)?.cancel();
    unawaited(markAlarmDecisionClosed(orderId));
  }

  /// يوقف رنين طلب ردّ عليه المزوّد أو لم يعد بانتظار ردّه.
  Future<void> cancelNewOrder(String orderId) async {
    _ringingNewOrders.remove(orderId);
    _newOrderStopTimers.remove(orderId)?.cancel();
    if (NativeAlarmBridge.isSupported) {
      await NativeAlarmBridge.instance.stop(orderId: orderId, sos: false);
    }
    unawaited(_stopSiren(orderId));
    await init();
    try {
      await _plugin.cancel(id: newOrderNotificationId(orderId));
    } catch (e) {
      debugPrint('[OrderAlarm] new order cancel failed: $e');
    }
  }

  /// «إغلاق المنبّه» من نافذة الواردة: يوقف الرنين فوراً ويُكتم هذا الطلب حتى
  /// يفتح المزوّد تفاصيله ([openDecisionScreen] يمسح الكتم). الخادم يعيد دفع
  /// الطلب كل دقيقة ما دام pending — الحارس يقرأ الكتم من التخزين فيمنع
  /// إعادة الرنين حتى لو بدأ المنبّه من الخدمة الأصلية والتطبيق مغلق.
  Future<void> muteNewOrder(String orderId) async {
    await markAlarmMuted(orderId);
    await cancelNewOrder(orderId);
  }

  /// يرنّ منبّه نداء نجدة وارد (التطبيق مفتوح: النظام لا يعرض إشعار FCM في
  /// المقدمة، فبدون رنين محلي يظهر النداء صامتًا). الصفارة ترن في حلقة حتى
  /// القبول أو الرفض أو انتهاء النافذة — مثل منبّه المكالمة، لا نقرة واحدة.
  Future<void> ringSos({
    required String orderId,
    required String? title,
    required String? body,
  }) async {
    if (_ringingSos.contains(orderId)) return; // الرنين قائم بالفعل
    await init();
    _ringingSos.add(orderId);
    _sosStopTimers[orderId] = Timer(
      _sosRingMaxDuration,
      () => unawaited(cancelSos(orderId)),
    );
    if (NativeAlarmBridge.isSupported) {
      await NativeAlarmBridge.instance.start(
        orderId: orderId,
        title: title,
        body: body,
        sos: true,
        userId: _currentUserId,
      );
      return;
    }
    unawaited(_startSiren(orderId));
    try {
      await _plugin.show(
        id: sosNotificationId(orderId),
        title: title ?? sosChannelName,
        body: body,
        notificationDetails: _sosDetails,
        payload: alarmPayload(_sosPayloadPrefix, orderId),
      );
    } catch (e) {
      debugPrint('[OrderAlarm] sos ring failed: $e');
    }
  }

  /// شاشة استلام النداء فُتحت — نسجّل ذلك فقط، والرنين يستمر فوقها حتى
  /// يردّ المزوّد (خلاف شاشة السعر: هنا القرار تحت صوت المنبّه مقصود).
  void openSosDecisionScreen(String orderId) {
    _sosDecisionScreenOpen.add(orderId);
  }

  void closeSosDecisionScreen(String orderId) {
    _sosDecisionScreenOpen.remove(orderId);
  }

  /// يوقف رنين نداء نجدة قُبل أو رُفض أو لم يعد واردًا.
  Future<void> cancelSos(String orderId) async {
    _ringingSos.remove(orderId);
    _sosStopTimers.remove(orderId)?.cancel();
    if (NativeAlarmBridge.isSupported) {
      await NativeAlarmBridge.instance.stop(orderId: orderId, sos: true);
    }
    unawaited(_stopSiren(orderId));
    await init();
    try {
      await _plugin.cancel(id: sosNotificationId(orderId));
    } catch (e) {
      debugPrint('[OrderAlarm] sos cancel failed: $e');
    }
  }

  /// يشغّل صفارة الإنذار في حلقة على مسار صوت المنبّه (Android):
  /// لا تسمع لخفض الصوت العادي، وتُرسم كمنبّه حقيقي. صفارة واحدة مشتركة
  /// بين كل المنبّهات النشطة — تبدأ مع أول أمر وتتوقف مع آخر إلغاء.
  Future<void> _startSiren(String orderId) async {
    _sirenOrders.add(orderId);
    if (NativeAlarmBridge.isSupported) return; // الصوت في الخدمة الأصلية
    if (_sirenPlaying) return;
    _sirenPlaying = true;
    try {
      final player = _siren ??= AudioPlayer();
      try {
        await player.setAudioContext(AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.alarm,
            audioFocus: AndroidAudioFocus.gain,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const <AVAudioSessionOptions>{
              AVAudioSessionOptions.duckOthers,
            },
          ),
        ));
      } catch (e) {
        debugPrint('[OrderAlarm] siren context failed: $e');
      }
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(AssetSource(_sirenAsset), volume: 1.0);
    } catch (e) {
      _sirenPlaying = false;
      debugPrint('[OrderAlarm] siren play failed: $e');
    }
  }

  Future<void> _stopSiren(String orderId) async {
    _sirenOrders.remove(orderId);
    if (_sirenOrders.isNotEmpty || !_sirenPlaying) return;
    _sirenPlaying = false;
    try {
      await _siren?.stop();
    } catch (e) {
      debugPrint('[OrderAlarm] siren stop failed: $e');
    }
  }

  /// يمسح أي رنين منبّه لطلب لم يعد `pending` (ردّ من جهاز آخر، انتهت مدة
  /// الطلب، أُلغي). يغطي أيضًا إشعارًا ظلّ معروضًا بعد إغلاق التطبيق عبر
  /// قائمة الإشعارات النشطة في أندرويد.
  ///
  /// قائمة الصفحة قد تكون قديمة: استعلام بدأ قبل وصول الطلب يرجع بلا الطلب
  /// الجديد. لذلك لا نوقف رنينًا لمجرد غيابه من القائمة — نقرأ حالة الطلب
  /// نفسه، وفشل القراءة (شبكة) يُبقي الرنين؛ سقف الخدمة (5 دقائق) وإعادة
  /// الدفع من الخادم يحسمان الحالة بلا مخاطرة كتم منبه صحيح.
  Future<void> reconcileNewOrders(Set<String> pendingOrderIds) async {
    await init();
    final candidates = _ringingNewOrders
        .where((id) => !pendingOrderIds.contains(id))
        .toList(growable: false);
    final verifiedStale = <String>{
      for (final id in candidates)
        if (await _isOrderGoneOrResolved(id)) id,
    };
    for (final id in verifiedStale) {
      await cancelNewOrder(id);
    }
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final active = await android?.getActiveNotifications();
      for (final notification in active ?? const <ActiveNotification>[]) {
        // قناتا المنبّه (v2 القديمة وv3 كاملة الشاشة): أي إشعار معلّق لطلب
        // لم يعد pending يُزال، أياً كانت القناة التي أنشأته.
        if (notification.channelId != newOrderChannelId &&
            notification.channelId != newOrderAlarmChannelId) {
          continue;
        }
        final payload = notification.payload ?? '';
        String? orderId;
        if (payload.startsWith(_incomingPayloadPrefix)) {
          orderId = parseAlarmPayload(payload, _incomingPayloadPrefix).$1;
        } else if (payload.startsWith(_newOrderPayloadPrefix)) {
          orderId = parseAlarmPayload(payload, _newOrderPayloadPrefix).$1;
        }
        if (orderId != null &&
            (pendingOrderIds.contains(orderId) ||
                !verifiedStale.contains(orderId))) {
          continue;
        }
        final activeId = notification.id;
        if (activeId != null) await _plugin.cancel(id: activeId);
      }
    } catch (e) {
      debugPrint('[OrderAlarm] new order reconcile failed: $e');
    }
  }

  /// هل حسمنا أن الطلب لم يعد بانتظار رد؟ `false` عند أي شك (صف غير مرئي أو
  /// فشل قراءة) — الشك لا يوقف منبّهًا.
  Future<bool> _isOrderGoneOrResolved(String orderId) async {
    try {
      final row = await Supabase.instance.client
          .from('orders')
          .select('status')
          .eq('id', orderId)
          .maybeSingle();
      final status = row?['status'] as String?;
      return status != null && status != 'pending';
    } catch (_) {
      return false;
    }
  }

  /// معرّف ثابت لكل طلب: أول 8 أحرف من الـ UUID. ثابت بين التشغيلات (بخلاف
  /// String.hashCode) حتى يُلغي التشغيلُ التالي منبّهًا جدوله التشغيل السابق.
  /// معالج FCM الخلفي يستخدمه أيضاً كي يستبدل إشعارُه إشعارَ الواجهة.
  static int notificationId(String orderId) {
    final hex = orderId.replaceAll('-', '');
    if (hex.length >= 8) {
      final parsed = int.tryParse(hex.substring(0, 8), radix: 16);
      if (parsed != null) return parsed & 0x7fffffff;
    }
    return orderId.hashCode & 0x7fffffff;
  }

  /// معرّف الرنين يشارك منبّه الصمت نفس المعرّف الأساسي لكن في النطاق الأعلى،
  /// فلا يتصادم منبّهان لنفس الطلب حتى لو تتابعا على نفس الجهاز.
  static int newOrderNotificationId(String orderId) =>
      notificationId(orderId) ^ 0x40000000;

  /// نطاق مختلف عن رنين الطلب الجديد ومنبّه الصمت حتى لا يتصادم إشعاران
  /// لنفس الطلب على نفس الجهاز.
  static int sosNotificationId(String orderId) =>
      notificationId(orderId) ^ 0x20000000;

  NotificationDetails get _sosDetails {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        sosChannelId,
        sosChannelName,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList(
          const <int>[0, 800, 300, 800, 300, 800],
        ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        // كل وصول يعيد الرنين — لا كتم للتحديث المتكرر.
        onlyAlertOnce: false,
        icon: 'ic_stat_mahwar',
        color: null,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  /// إشعار نافذة المنبّه: قناة v3 حصراً + full-screen intent، فيُفتح فوق
  /// شاشة القفل بنفس مسار إشعار المكالمة (Android يمنح إطلاق FSI عرضاً فوق
  /// القفل). نفس دلالات القناة الذرّية السابقة (صوت منبّه/اهتزاز/تجاوز الكتم
  /// حسب إعداد النظام) زائد "شاشة" لا "باند" فقط.
  NotificationDetails get _newOrderAlarmDetails {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        newOrderAlarmChannelId,
        newOrderAlarmChannelName,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList(
          const <int>[0, 800, 300, 800, 300, 800],
        ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        // كل وصول يعيد الرنين — لا كتم للتحديث المتكرر.
        onlyAlertOnce: false,
        icon: 'ic_stat_mahwar',
        color: null,
        fullScreenIntent: true,
        visibility: NotificationVisibility.public,
        autoCancel: true,
        ticker: newOrderChannelName,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  NotificationDetails get _details {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: _channelDescription,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        playSound: true,
        enableVibration: true,
        vibrationPattern: Int64List.fromList(const <int>[0, 800, 400, 800]),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        onlyAlertOnce: true,
        icon: 'ic_stat_mahwar',
        color: null,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBanner: true,
        interruptionLevel: InterruptionLevel.timeSensitive,
      ),
    );
  }

  /// أندرويد 14+ يرفض المنبّه الدقيق بلا إذن خاص. لا نفتح الإعدادات من هنا:
  /// فتحها وسط قبول العرض كان يقطع المستخدم بصفحة نظام إنجليزية. الطلب يتم
  /// من حوار عربي هادئ ([requestExactAlarmsPermission])، وهنا نجدول ما
  /// نستطيعه فقط (وإن رُفض: غير دقيق بدل أن نفقد المنبّه كليًا).
  Future<AndroidScheduleMode> _scheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (await android?.canScheduleExactNotifications() == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (e) {
      debugPrint('[OrderAlarm] exact permission check failed: $e');
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// هل يسمح النظام حاليًا بالمنبّه الدقيق؟ أندرويد فقط قد يمنعه.
  Future<bool> canScheduleExactAlarms() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.canScheduleExactNotifications() ?? false;
    } catch (e) {
      debugPrint('[OrderAlarm] exact permission check failed: $e');
      return false;
    }
  }

  /// يفتح صفحة إعدادات «المنبهات الدقيقة» — يُستدعى من حوار عربي يشرح السبب،
  /// ومرة واحدة لكل جلسة. مأمون إن كان الإذن ممنوحًا أصلًا.
  Future<void> requestExactAlarmsPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (_exactPermissionAsked) return;
    _exactPermissionAsked = true;
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('[OrderAlarm] exact permission request failed: $e');
    }
  }

  /// إذن «فتح الشاشة كاملة» على أندرويد 14+: يُفتح من صفحة النظام التي
  /// يشرحها حوار [incoming_alarm_intro] — وإلا يُسقط النظام المنبّه إلى
  /// إشعار عادي (بصوت واهتزاز مما زال ينبّه، لكن بلا نافذة مكالمة).
  Future<void> requestFullScreenIntentPermission() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await init();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestFullScreenIntentPermission();
    } catch (e) {
      debugPrint('[OrderAlarm] full screen intent request failed: $e');
    }
  }

  void _onTap(NotificationResponse response) {
    unawaited(_handleTap(response));
  }

  Future<void> _handleTap(NotificationResponse response) async {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if (payload.startsWith(_incomingPayloadPrefix)) {
      final (orderId, payloadUser) = parseAlarmPayload(
        payload,
        _incomingPayloadPrefix,
      );
      if (orderId.isEmpty) return;
      if (!await _alarmForCurrentUser(
        orderId,
        payloadUser,
        allowUnassigned: false,
      )) {
        return;
      }
      // النافذة بنمط المكالمة أولاً؛ زرها الوحيد يفتح شاشة السعر.
      unawaited(ensureIncomingRinging(orderId));
      openIncomingWindow(orderId);
      return;
    }
    if (payload.startsWith(_newOrderPayloadPrefix)) {
      final (orderId, payloadUser) = parseAlarmPayload(
        payload,
        _newOrderPayloadPrefix,
      );
      if (orderId.isEmpty) return;
      if (!await _alarmForCurrentUser(
        orderId,
        payloadUser,
        allowUnassigned: false,
      )) {
        return;
      }
      // شاشة السعر تتعامل بنفسها مع طلب انتهت مدته برسالة ودية.
      appRouter.push('/request/quote?orderId=$orderId');
      return;
    }
    if (payload.startsWith(_sosPayloadPrefix)) {
      final (orderId, payloadUser) = parseAlarmPayload(
        payload,
        _sosPayloadPrefix,
      );
      if (orderId.isEmpty) return;
      if (!await _alarmForCurrentUser(
        orderId,
        payloadUser,
        allowUnassigned: true,
      )) {
        return;
      }
      appRouter.push('/sos/incoming?orderId=$orderId');
      return;
    }
    appRouter.push('/request/track?orderId=$payload');
  }
}

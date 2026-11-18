import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../router/app_router.dart';
import '../utils/provider_silence.dart';

/// منبّه محلي رنّان لصمت المزوّد — نسخة أوفلاين من تحذير العميل —
/// وقناة منبّه الطلبات الجديدة للمزوّد (الرنين الأمامي أثناء فتح التطبيق).
///
/// القاعدة: لا خدمة تعمل في الخلفية ولا استطلاع دوري ولا GPS على جهاز العميل.
/// كل نقطة موقع تصل من المزوّد تُعيد جدولة **إشعار نظام واحد** بعد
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

  /// قناة الطلبات الجديدة للمزوّد — نفس معرف القناة المنشأة أصلًا في
  /// `MahwarApplication.kt` (بصوت منبّه وأقصى أهمية). التكرار لا يعتمد على
  /// التطبيق: الخادم يعيد دفع نفس الإشعار كل دقيقة حتى يستجيب المزوّد.
  static const String newOrderChannelId = 'mahwar_new_order';
  static const String newOrderChannelName = 'طلب جديد';

  /// بادئة الحمولة تميّز منبّه الطلب الجديد (يفتح شاشة السعر) عن منبّه الصمت
  /// (يفتح شاشة التتبع) لأن كليهما يمرّ عبر نفس معالج اللمس.
  static const String _newOrderPayloadPrefix = 'new_order:';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _exactPermissionAsked = false;

  /// طلبات رنّ منبّهها أمام المستخدم الآن (لإيقافها عند الردّ).
  final Set<String> _ringingNewOrders = <String>{};

  /// طلبات شاشة قرارها مفتوحة الآن — لا نرنّ فوقها وهي بيد المزوّد.
  final Set<String> _decisionScreenOpen = <String>{};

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
          enableVibration: true,
          vibrationPattern: Int64List.fromList(const <int>[0, 800, 300, 800, 300, 800]),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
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

  /// يرنّ منبّه طلب جديد أمام المستخدم. رسائل FCM والتطبيق مفتوح لا يعرضها
  /// النظام (نعرض نحن باند لثوانٍ)، فبدون هذا الرنين لا يسمع المزوّد الطلب
  /// إلا إذا تصفّح. الخادم يعيد إرسال الرسالة كل دقيقة، وكل وصول يعيد الرنين —
  /// فيظل المنبّه متكررًا حتى يردّ المزوّد.
  Future<void> ringNewOrder({
    required String orderId,
    required String? title,
    required String? body,
  }) async {
    // المزوّد يشوف شاشة القرار أصلًا — الرنين فيها يعطّل الكتابة بلا فائدة.
    if (_decisionScreenOpen.contains(orderId)) return;
    await init();
    _ringingNewOrders.add(orderId);
    try {
      await _plugin.show(
        id: newOrderNotificationId(orderId),
        title: title ?? newOrderChannelName,
        body: body,
        notificationDetails: _newOrderDetails,
        payload: '$_newOrderPayloadPrefix$orderId',
      );
    } catch (e) {
      debugPrint('[OrderAlarm] new order ring failed: $e');
    }
  }

  /// شاشة قرار الطلب فُتحت: أوقف الرنين واكتمه ما دامت مفتوحة. عند الخروج
  /// بلا ردّ يعود الرنين مع أول إعادة دفع من الخادم (الطلب ما زال pending).
  Future<void> openDecisionScreen(String orderId) async {
    _decisionScreenOpen.add(orderId);
    await cancelNewOrder(orderId);
  }

  void closeDecisionScreen(String orderId) {
    _decisionScreenOpen.remove(orderId);
  }

  /// يوقف رنين طلب ردّ عليه المزوّد أو لم يعد بانتظار ردّه.
  Future<void> cancelNewOrder(String orderId) async {
    _ringingNewOrders.remove(orderId);
    await init();
    try {
      await _plugin.cancel(id: newOrderNotificationId(orderId));
    } catch (e) {
      debugPrint('[OrderAlarm] new order cancel failed: $e');
    }
  }

  /// يمسح أي رنين منبّه لطلب لم يعد `pending` (ردّ من جهاز آخر، انتهت مدة
  /// الطلب، أُلغي). يغطي أيضًا إشعارًا ظلّ معروضًا بعد إغلاق التطبيق عبر
  /// قائمة الإشعارات النشطة في أندرويد.
  Future<void> reconcileNewOrders(Set<String> pendingOrderIds) async {
    await init();
    _ringingNewOrders.removeWhere((id) => !pendingOrderIds.contains(id));
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final active = await android?.getActiveNotifications();
      for (final notification in active ?? const <ActiveNotification>[]) {
        if (notification.channelId != newOrderChannelId) continue;
        final payload = notification.payload ?? '';
        if (payload.startsWith(_newOrderPayloadPrefix) &&
            pendingOrderIds.contains(
              payload.substring(_newOrderPayloadPrefix.length),
            )) {
          continue;
        }
        final activeId = notification.id;
        if (activeId != null) await _plugin.cancel(id: activeId);
      }
    } catch (e) {
      debugPrint('[OrderAlarm] new order reconcile failed: $e');
    }
  }

  /// معرّف ثابت لكل طلب: أول 8 أحرف من الـ UUID. ثابت بين التشغيلات (بخلاف
  /// String.hashCode) حتى يُلغي التشغيلُ التالي منبّهًا جدوله التشغيل السابق.
  @visibleForTesting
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
  @visibleForTesting
  static int newOrderNotificationId(String orderId) =>
      notificationId(orderId) ^ 0x40000000;

  NotificationDetails get _newOrderDetails {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        newOrderChannelId,
        newOrderChannelName,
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

  /// أندرويد 14+ يرفض المنبّه الدقيق بلا إذن خاص. نطلبه مرة واحدة عند أول
  /// حاجة حقيقية (طلب مؤكَّد قيد التتبع)، وإن رُفض نجدول غير دقيق بدل أن
  /// نفقد المنبّه كليًا (قد يتأخر دقائق في وضع Doze).
  Future<AndroidScheduleMode> _scheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      if (await android?.canScheduleExactNotifications() == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
      if (!_exactPermissionAsked) {
        _exactPermissionAsked = true;
        await android?.requestExactAlarmsPermission();
        if (await android?.canScheduleExactNotifications() == true) {
          return AndroidScheduleMode.exactAllowWhileIdle;
        }
      }
    } catch (e) {
      debugPrint('[OrderAlarm] exact permission check failed: $e');
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  void _onTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    if (payload.startsWith(_newOrderPayloadPrefix)) {
      final orderId = payload.substring(_newOrderPayloadPrefix.length);
      if (orderId.isEmpty) return;
      // شاشة السعر تتعامل بنفسها مع طلب انتهت مدته برسالة ودية.
      appRouter.push('/request/quote?orderId=$orderId');
      return;
    }
    appRouter.push('/request/track?orderId=$payload');
  }
}

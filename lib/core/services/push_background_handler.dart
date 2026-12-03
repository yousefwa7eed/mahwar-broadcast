import 'dart:ui';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'order_alarm_ack.dart';
import 'order_alarm_service.dart' show OrderAlarmService;

/// على أندرويد الخدمة الأصلية (`NewOrderAlarmService`) هي المصدر الوحيد
/// للإشعار والرنين: تبدأ من مستقبل FCM قبل ولادة هذا الـ isolate. عرض إشعار
/// هنا فوقه كان يضع إشعارين في الدرج لكل طلب (كل واحد بصوت منبّه)، والثاني
/// لا يعرف كتم «إغلاق المنبّه». لا نعتمد على ذلك عمياء: المستقبل يكتب علامة
/// [alarmHandledNatively]، وإن غابت (رفض النظام بدء الخدمة) يعمل هذا البديل.
Future<bool> _androidAlreadyHandled(String orderId) async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  return alarmHandledNatively(orderId);
}

/// معالج FCM الخلفي (تطبيق مغلق/في الخلفية): يبني **إشعار المنبّه بنفسه**
/// بإذن full-screen intent بدل الاعتماد على عرض النظام التلقائي.
///
/// لماذا data-only؟ رسالة FCM من نوع notification يعرضها النظام وحده ولا
/// تُشغّل أي كود لدينا — فلا سبيل لإضافة full-screen intent. لذلك تُرسل دالة
/// الحافة منبّهات `new_order`/`sos_request` كحمولة بيانات خالصة، ويُبنى
/// الإشعار هنا: قناة v3 بصوت المنبّه المدمج + اهتزاز + فتح نافذة الواردة.
///
/// هذا الـ isolate لا يرى ذاكرة التطبيق، فيقرأ حارسَي التخزين المشتركين:
///  - `alarm_decision_open_*`: المزوّد فتح تفاصيل الطلب الآن → لا نزعجه.
///  - `alarm_target_user_id`: جهاز بدّل حساباته → إشعار الحساب القديم لا يرنّ.
///
/// أي فشل يُبتلع: أسوأ الحالات إشعار متأخر/غائب، وليس تعطّل الاستلام.
/// الخادم يعيد الدفع كل دقيقة والمحاولة التالية تشفيه.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    DartPluginRegistrant.ensureInitialized();
  } catch (_) {
    // بيئة بلا تسجيل إضافات — نحاول البناء على أي حال.
  }
  try {
    final data = message.data;
    final type = (data['type'] as String?) ?? '';
    if (type != 'new_order' && type != 'sos_request') return;

    final orderId = (data['order_id'] as String?) ?? '';
    if (orderId.isEmpty) return;

    // أندرويد: الخدمة الأصلية تعاملت مع الدفعة — إشعارها هو الوحيد.
    if (await _androidAlreadyHandled(orderId)) return;

    final targetUser = (data['user_id'] as String?) ?? '';
    if (!await alarmTargetsStoredUser(targetUser)) return;

    // تفاصيل الطلب مفتوحة أمام المزوّد (يُجدَّد إقرارها كل ٤٥ث) — لا منبّه.
    if (type == 'new_order' && await isAlarmDecisionOpen(orderId)) return;
    // «إغلاق المنبّه» يُحترم في البديل أيضاً (المسار الأصلي يقرأه بنفسه).
    if (type == 'new_order' && await isAlarmMuted(orderId)) return;

    final isSos = type == 'sos_request';
    final channelId = isSos ? _sosChannelId : _alarmChannelId;
    final channelName = isSos ? _sosChannelName : _alarmChannelName;
    final fallbackTitle = isSos ? _sosChannelName : _alarmChannelName;
    final title =
        ((data['title'] as String?) ?? message.notification?.title ?? '')
            .trim();
    final body =
        ((data['body'] as String?) ?? message.notification?.body ?? '').trim();

    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_mahwar'),
      ),
    );

    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    // إنشاء متطابق المعرّف لا يغيّر قناة قائمة؛ يغطي أول تشغيل قبل أن
    // يصل init الرئيسي لأي سبب.
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        channelName,
        importance: Importance.max,
        playSound: true,
        sound: const RawResourceAndroidNotificationSound('mahwar_alarm'),
        enableVibration: true,
        vibrationPattern: Int64List.fromList(
          const <int>[0, 800, 300, 800, 300, 800],
        ),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await plugin.show(
      id: alarmNotificationId(orderId, isSos: isSos),
      title: title.isEmpty ? fallbackTitle : title,
      body: body.isEmpty ? null : body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList(
            const <int>[0, 800, 300, 800, 300, 800],
          ),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          onlyAlertOnce: false,
          icon: 'ic_stat_mahwar',
          fullScreenIntent: true,
          visibility: NotificationVisibility.public,
          autoCancel: true,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBanner: true,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      ),
      // معرّف المستقبِل داخل الحمولة: لمسة بعد تبديل الحسابات لا تفتح شاشة
      // مزوّد فوق حساب آخر — التحقق محلي بلا شبكة (OrderAlarmService).
      payload: isSos
          ? 'sos:$orderId|$targetUser'
          : 'incoming:$orderId|$targetUser',
    );
  } catch (e) {
    debugPrint('[PushBG] alarm handler failed: $e');
  }
}

const String _alarmChannelId = 'mahwar_new_order_v3';
const String _alarmChannelName = 'طلب جديد — منبّه';
const String _sosChannelId = 'mahwar_sos_v3';
const String _sosChannelName = 'نداء نجدة فوري';

/// نفس حسابات OrderAlarmService (نطاقات XOR منفصلة) كي يستبدل إشعارُ
/// الخلفية إشعارَ الواجهة لنفس الطلب بدل تكديس إشعارين.
@visibleForTesting
int alarmNotificationId(String orderId, {required bool isSos}) {
  return isSos
      ? OrderAlarmService.sosNotificationId(orderId)
      : OrderAlarmService.newOrderNotificationId(orderId);
}

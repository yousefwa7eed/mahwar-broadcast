import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// إطلاق ناتج عن منبّه أصلي: إشعار الخدمة أو full-screen intent فتح
/// MainActivity ببيانات الطلب، ونحن نوجّهه للشاشة الصحيحة.
@immutable
class NativeAlarmLaunch {
  final String orderId;

  /// `incoming` | `quote` | `sos_incoming` (انظر NewOrderAlarmService.kt).
  final String open;
  final String? userId;

  const NativeAlarmLaunch({
    required this.orderId,
    required this.open,
    this.userId,
  });

  static NativeAlarmLaunch? fromMap(Object? value) {
    if (value is! Map) return null;
    final orderId = value['orderId'] as String?;
    if (orderId == null || orderId.isEmpty) return null;
    final open = value['open'] as String?;
    final userId = value['userId'] as String?;
    return NativeAlarmLaunch(
      orderId: orderId,
      open: (open == null || open.isEmpty) ? 'incoming' : open,
      userId: (userId == null || userId.isEmpty) ? null : userId,
    );
  }
}

/// جسر المنبّه الأصلي (Android فقط). الرنين والإشعار كاملان داخل
/// `NewOrderAlarmService`؛ دور Dart هنا توجيه الشاشات وإبلاغ الخدمة متى
/// يتوقف الرنين — لا صوت ولا مؤقّتات في isolate قد يُقتل.
///
/// كل نداء ملفوف بtry/catch: بيئات الاختبار وبلا كود أصلي تعطي
/// MissingPluginException، والمنبّه طبقة إضافية لا يجوز أن تُسقط أي شاشة.
class NativeAlarmBridge {
  NativeAlarmBridge._();
  static final NativeAlarmBridge instance = NativeAlarmBridge._();

  static const MethodChannel _method = MethodChannel('app.mahwar/alarm');
  static const EventChannel _events = EventChannel('app.mahwar/alarm/events');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Stream<NativeAlarmLaunch>? _launches;

  /// إطلاقات المنبّه أثناء حياة التطبيق (نقر إشعار/FSI فوق نشاط حيّ).
  Stream<NativeAlarmLaunch> get launches =>
      _launches ??= _events
          .receiveBroadcastStream()
          .map(NativeAlarmLaunch.fromMap)
          .where((launch) => launch != null)
          .cast<NativeAlarmLaunch>()
          .handleError((Object _) {});

  /// إطلاق بارد: التطبيق كان مقتولاً وفتحه full-screen intent. تُقرأ مرة
  /// واحدة فقط ثم تُمحى أصلياً.
  Future<NativeAlarmLaunch?> takeLaunchIntent() async {
    if (!isSupported) return null;
    try {
      return NativeAlarmLaunch.fromMap(
        await _method.invokeMethod<Object?>('getLaunchIntent'),
      );
    } catch (e) {
      debugPrint('[NativeAlarm] launch intent failed: $e');
      return null;
    }
  }

  Future<void> start({
    required String orderId,
    required String? title,
    required String? body,
    required bool sos,
    required String? userId,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('start', {
        'orderId': orderId,
        'title': title,
        'body': body,
        'sos': sos,
        'userId': userId,
      });
    } catch (e) {
      debugPrint('[NativeAlarm] start failed: $e');
    }
  }

  Future<void> stop({
    required String orderId,
    required bool sos,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('stop', {
        'orderId': orderId,
        'sos': sos,
      });
    } catch (e) {
      debugPrint('[NativeAlarm] stop failed: $e');
    }
  }

  /// شاشة الواردة تُظهر فوق شاشة القفل مثل نافذة مكالمة، وتُلغيه عند مغادرتها.
  Future<void> setShowOnLock(bool enabled) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('setShowOnLock', {'enabled': enabled});
    } catch (e) {
      debugPrint('[NativeAlarm] show-on-lock failed: $e');
    }
  }
}

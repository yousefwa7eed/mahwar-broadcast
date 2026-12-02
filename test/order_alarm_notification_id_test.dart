import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/order_alarm_service.dart';
import 'package:mahwar/core/services/push_background_handler.dart';

/// معرّفات إشعارات المنبّه يجب أن تكون ثابتة بين التشغيلات (حتى يلغي التشغيل
/// التالي ما جدوله السابق) ومختلفة بين منبّه الصمت ومنبّه الطلب الجديد لنفس
/// الطلب.
void main() {
  const orderId = 'a1b2c3d4-1111-2222-3333-444455556666';

  test('المعرّف ثابت لنفس الطلب بين الاستدعاءات', () {
    expect(
      OrderAlarmService.notificationId(orderId),
      OrderAlarmService.notificationId(orderId),
    );
    expect(
      OrderAlarmService.newOrderNotificationId(orderId),
      OrderAlarmService.newOrderNotificationId(orderId),
    );
  });

  test('منبّه الطلب الجديد لا يشارك معرّف منبّه الصمت لنفس الطلب', () {
    expect(
      OrderAlarmService.newOrderNotificationId(orderId),
      isNot(OrderAlarmService.notificationId(orderId)),
    );
  });

  test('المعرّفان داخل نطاق int غير الموقّع الذي يقبله أندرويد', () {
    for (final id in [
      OrderAlarmService.notificationId(orderId),
      OrderAlarmService.newOrderNotificationId(orderId),
    ]) {
      expect(id, greaterThanOrEqualTo(0));
      expect(id, lessThanOrEqualTo(0x7fffffff));
    }
  });

  test('معالج الخلفية يستخدم نفس معرّفات الواجهة (استبدال لا تكديس)', () {
    expect(
      alarmNotificationId(orderId, isSos: false),
      OrderAlarmService.newOrderNotificationId(orderId),
    );
    expect(
      alarmNotificationId(orderId, isSos: true),
      OrderAlarmService.sosNotificationId(orderId),
    );
  });

  // حمولة الإشعار تحمل معرّف المستقبِل بعد `|` كي يتحقق اللمس من الحساب
  // محليًا: إشعار حساب سابق على جهاز بدّل حساباته لا يفتح شاشة مزوّد.
  test('فكّ حمولة المنبّه: طلب + حساب المستقبِل', () {
    final (id, uid) = OrderAlarmService.parseAlarmPayload(
      'incoming:$orderId|provider-user-id',
      'incoming:',
    );
    expect(id, orderId);
    expect(uid, 'provider-user-id');
  });

  test('فكّ حمولة قديمة بلا معرّف حساب يترك الحساب فارغًا', () {
    final (id, uid) = OrderAlarmService.parseAlarmPayload(
      'new_order:$orderId',
      'new_order:',
    );
    expect(id, orderId);
    expect(uid, isNull);
  });

  test('فكّ حمولة النجدة يحافظ على معرّف الطلب كاملًا', () {
    final (id, uid) = OrderAlarmService.parseAlarmPayload(
      'sos:$orderId|some-user',
      'sos:',
    );
    expect(id, orderId);
    expect(uid, 'some-user');
  });
}

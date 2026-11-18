import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/order_alarm_service.dart';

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
}

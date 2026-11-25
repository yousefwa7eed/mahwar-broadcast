// قراءة بيانات «تسجيل الدخول من جهاز جديد» من metadata الإشعار: معرّف
// الجهاز والمنصة وإحداثيات لحظة الدخول. الواجهة تعتمد عليها لإخفاء الإشعار
// على الجهاز نفسه، ورسم الخريطة، وتحديد الجهاز الذي يُنهى هو الآخر.

import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/notification_model.dart';

NotificationModel login(Map<String, dynamic>? metadata) {
  return NotificationModel.fromJson({
    'id': '00000000-0000-0000-0000-000000000001',
    'user_id': '00000000-0000-0000-0000-000000000002',
    'type': 'new_device_login',
    'metadata': ?metadata,
  });
}

void main() {
  test('deviceId و devicePlatform من metadata، والفارغ يعود null', () {
    final full = login(const {
      'device_id': '3f2a9c1e-1111-4222-8333-444455556666',
      'platform': 'Android',
    });
    expect(full.deviceId, '3f2a9c1e-1111-4222-8333-444455556666');
    expect(full.devicePlatform, 'android');

    final empty = login(const {'device_id': '  ', 'platform': ''});
    expect(empty.deviceId, isNull);
    expect(empty.devicePlatform, isNull);

    expect(login(null).deviceId, isNull);
  });

  test('الإحداثيات تُقبل رقمًا أو نصًا، وتُرفض خارج النطاق أو غير الرقمية', () {
    final numeric = login(const {'lat': 30.0444, 'lng': 31.2357});
    expect(numeric.loginLatitude, closeTo(30.0444, 1e-9));
    expect(numeric.loginLongitude, closeTo(31.2357, 1e-9));

    final textual = login(const {'lat': '30.5', 'lng': '31.5'});
    expect(textual.loginLatitude, closeTo(30.5, 1e-9));
    expect(textual.loginLongitude, closeTo(31.5, 1e-9));

    final invalid = login(const {
      'lat': 91,
      'lng': -181,
    });
    expect(invalid.loginLatitude, isNull);
    expect(invalid.loginLongitude, isNull);

    final garbage = login(const {'lat': 'north', 'lng': null});
    expect(garbage.loginLatitude, isNull);
    expect(garbage.loginLongitude, isNull);
  });

  test('إشعار قديم بلا إحداثيات لا يكسر القيم الأخرى', () {
    final legacy = login(const {'platform': 'ios'});
    expect(legacy.loginLatitude, isNull);
    expect(legacy.loginLongitude, isNull);
    expect(legacy.deviceId, isNull);
    expect(legacy.devicePlatform, 'ios');
  });
}

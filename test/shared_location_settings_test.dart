// إعدادات تيار الموقع أثناء الطلب النشط: يجب أن تُنتج خدمة أمامية على
// أندرويد وتحديثات خلفية على iOS، وإلا توقّف البثّ بمجرد تصغير التطبيق وبقي
// الطلب المؤكَّد بلا موقع حتى الإغلاق التلقائي.

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:mahwar/core/services/shared_location_settings.dart';

LocationSettings build(TargetPlatform platform) => buildSharedLocationSettings(
  notificationTitle: 'محور — في طلب جاري',
  notificationText: 'بنشارك موقعك مع الطرف الآخر لحد ما الطلب يخلص.',
  notificationChannelName: 'محور — في طلب جاري',
  platform: platform,
);

void main() {
  group('إعدادات الموقع المشترك', () {
    test('أندرويد: خدمة أمامية بإشعار ثابت', () {
      final settings = build(TargetPlatform.android);

      expect(settings, isA<AndroidSettings>());
      final android = settings as AndroidSettings;
      final config = android.foregroundNotificationConfig;
      expect(config, isNotNull);
      expect(config!.setOngoing, isTrue);
      expect(config.notificationTitle, 'محور — في طلب جاري');
      expect(config.notificationText, contains('بنشارك موقعك'));
      expect(android.distanceFilter, 25);
    });

    test('iOS: تحديثات خلفية بلا إيقاف تلقائي', () {
      final settings = build(TargetPlatform.iOS);

      expect(settings, isA<AppleSettings>());
      final ios = settings as AppleSettings;
      expect(ios.allowBackgroundLocationUpdates, isTrue);
      expect(ios.showBackgroundLocationIndicator, isTrue);
      expect(ios.pauseLocationUpdatesAutomatically, isFalse);
      expect(ios.activityType, ActivityType.otherNavigation);
    });

    test('سطح المكتب: تيار عادي بلا خدمة أمامية', () {
      final settings = build(TargetPlatform.windows);

      expect(settings, isA<LocationSettings>());
      expect(settings, isNot(isA<AndroidSettings>()));
      expect(settings, isNot(isA<AppleSettings>()));
      expect(settings.distanceFilter, 25);
    });
  });
}

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// إعدادات تيار الموقع الموحّد أثناء وجود طلب نشط.
///
/// الافتراضي في geolocator أن البثّ يتوقّف عند تصغير التطبيق أو قفل الشاشة.
/// الطلب النشط استثناء: خدمة أمامية (foreground service) على أندرويد بإشعار
/// ثابت، وتحديثات خلفية على iOS، فيستمر إرسال الموقع والتطبيق مصغَّر أو الشاشة
/// مقفولة. هذا هو الشرط الذي يجعل «إتمام الطلب» ممكناً دون أن يبقى التطبيق
/// مفتوحاً أمام المستخدم.
///
/// ما لا يغطّيه أي إعداد داخل التطبيق: إن أوقف المستخدم التطبيق نهائياً
/// (force-stop / swipe) فلا يعمل أي كود محلي؛ الخادم هو شبكة الأمان (إغلاق
/// الطلب المؤكَّد تلقائياً بعد 30 دقيقة بلا موقع).
LocationSettings buildSharedLocationSettings({
  required String notificationTitle,
  required String notificationText,
  required String notificationChannelName,
  int distanceFilter = 25,
  Duration interval = const Duration(seconds: 10),
  TargetPlatform? platform,
}) {
  final target = platform ?? defaultTargetPlatform;

  if (target == TargetPlatform.android) {
    return AndroidSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
      intervalDuration: interval,
      foregroundNotificationConfig: ForegroundNotificationConfig(
        notificationTitle: notificationTitle,
        notificationText: notificationText,
        notificationChannelName: notificationChannelName,
        // قناع أبيض فقط: أيقونة التطبيق الملونة تُرسم كما هي على الأجهزة
        // الحديثة فتظهر لوجو المحور بدل أيقونة شريط الحالة البيضاء.
        notificationIcon: const AndroidResource(
          name: 'ic_stat_mahwar',
          defType: 'drawable',
        ),
        setOngoing: true,
      ),
    );
  }

  if (target == TargetPlatform.iOS) {
    return AppleSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: distanceFilter,
      pauseLocationUpdatesAutomatically: false,
      activityType: ActivityType.otherNavigation,
      // مفعّلة فقط إن كان Info.plist يحوي UIBackgroundModes → location.
      allowBackgroundLocationUpdates: true,
      showBackgroundLocationIndicator: true,
    );
  }

  return LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: distanceFilter,
  );
}

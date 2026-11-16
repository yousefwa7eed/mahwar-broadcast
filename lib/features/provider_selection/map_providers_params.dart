/// بُناة معاملات RPC لخريطة الخدمات (الورش).
///
/// PostgREST يطابق الـ RPC بالاسم وأسماء الوسائط حرفياً. الدالة الحيَّة:
///
///   get_map_providers(user_lat double precision, user_lng double precision,
///     service_filter text DEFAULT NULL,
///     max_distance_meters double precision DEFAULT 50000)
///
/// بلا بادئة `p_` مثل `get_nearest_providers`. النتيجة تحمل إحداثيات موقع
/// العمل في `latitude/longitude`، وتستبعد مزوّدي الطوارئ وبلا موقع ورشة.
/// `test/map_providers_params_test.dart` يقفل هذه المفاتيح.
library;

Map<String, dynamic> buildMapProvidersParams({
  required double userLat,
  required double userLng,
  required String? serviceFilter,
  double maxDistanceMeters = 50000,
}) {
  return {
    'user_lat': userLat,
    'user_lng': userLng,
    'service_filter': serviceFilter,
    'max_distance_meters': maxDistanceMeters,
  };
}

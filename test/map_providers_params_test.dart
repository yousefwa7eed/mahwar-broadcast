import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/provider_selection/map_providers_params.dart';

void main() {
  group('buildMapProvidersParams', () {
    // التوقيع الحي: user_lat, user_lng, service_filter, max_distance_meters
    // (بلا بادئة p_). أي تغيير في الأسماء يكسر نداء خريطة الخدمات.
    test('contains exactly the live argument names', () {
      final params = buildMapProvidersParams(
        userLat: 30.05,
        userLng: 31.23,
        serviceFilter: 'towing',
      );

      expect(params.keys.toSet(), {
        'user_lat',
        'user_lng',
        'service_filter',
        'max_distance_meters',
      });
      expect(params.containsKey('p_user_lat'), isFalse);
      expect(params.containsKey('p_service_filter'), isFalse);
    });

    test('passes values through and defaults the radius to 50 km', () {
      final params = buildMapProvidersParams(
        userLat: 30.05,
        userLng: 31.23,
        serviceFilter: null,
      );

      expect(params['user_lat'], 30.05);
      expect(params['user_lng'], 31.23);
      expect(params['service_filter'], isNull);
      expect(params['max_distance_meters'], 50000);
    });

    test('honours a custom radius', () {
      final params = buildMapProvidersParams(
        userLat: 1,
        userLng: 2,
        serviceFilter: null,
        maxDistanceMeters: 25000,
      );

      expect(params['max_distance_meters'], 25000);
    });
  });
}

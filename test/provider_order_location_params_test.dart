import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/provider_home/provider_order_location_params.dart';

void main() {
  group('buildUpdateProviderOrderLocationParams', () {
    test('omits p_accuracy and pins exactly order + coords when accuracy is null',
        () {
      final params = buildUpdateProviderOrderLocationParams(
        orderId: '00000000-0000-0000-0000-000000000001',
        latitude: 30.05,
        longitude: 31.23,
      );

      expect(params.keys.toSet(), {'p_order_id', 'p_lat', 'p_lng'});
      expect(params['p_order_id'], '00000000-0000-0000-0000-000000000001');
      expect(params['p_lat'], 30.05);
      expect(params['p_lng'], 31.23);
      expect(params.containsKey('p_accuracy'), isFalse);
    });

    test('adds exactly p_accuracy when provided', () {
      final params = buildUpdateProviderOrderLocationParams(
        orderId: '00000000-0000-0000-0000-000000000001',
        latitude: 30.05,
        longitude: 31.23,
        accuracy: 12.5,
      );

      expect(
        params.keys.toSet(),
        {'p_order_id', 'p_lat', 'p_lng', 'p_accuracy'},
      );
      expect(params['p_accuracy'], 12.5);
    });

    test('never sends a provider id (identity comes from auth.uid() in the DB)',
        () {
      final params = buildUpdateProviderOrderLocationParams(
        orderId: '00000000-0000-0000-0000-000000000001',
        latitude: 1,
        longitude: 2,
        accuracy: 3,
      );

      expect(params.keys.any((k) => k.contains('provider')), isFalse);
      expect(params.keys.any((k) => k.contains('uid')), isFalse);
    });
  });
}

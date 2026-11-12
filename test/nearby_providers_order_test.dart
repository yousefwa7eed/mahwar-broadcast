import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/provider_details.dart';
import 'package:mahwar/features/provider_selection/nearby_providers_screen.dart';

ProviderDetails _provider(
  String id, {
  double distance = 0,
  bool busy = false,
  double rating = 5,
  int ratingCount = 10,
}) {
  return ProviderDetails(
    providerId: id,
    fullName: id,
    phoneNumber: '',
    workshopName: '',
    address: '',
    latitude: 0,
    longitude: 0,
    supportScope: 'both',
    hasVehicle: false,
    isOnline: true,
    isBusy: busy,
    avgRating: rating,
    ratingCount: ratingCount,
    services: const [],
    distanceMeters: distance,
  );
}

void main() {
  group('NearbyProvidersScreen.orderForDisplay', () {
    test('a busy provider goes last even when he is the closest', () {
      final ordered = NearbyProvidersScreen.orderForDisplay([
        _provider('busy-near', distance: 100, busy: true),
        _provider('free-far', distance: 900),
      ], matches: (_) => true);
      expect(ordered.map((p) => p.providerId), ['free-far', 'busy-near']);
    });

    test(
      'non-matching filter cards move to the bottom instead of vanishing',
      () {
        final ordered = NearbyProvidersScreen.orderForDisplay([
          _provider('near-no-rating', distance: 100, rating: 0, ratingCount: 0),
          _provider('far-rated', distance: 5000, rating: 4.8),
        ], matches: (p) => p.avgRating >= 4);
        expect(ordered.map((p) => p.providerId), [
          'far-rated',
          'near-no-rating',
        ]);
      },
    );

    test('inside the same group the nearest comes first', () {
      final ordered = NearbyProvidersScreen.orderForDisplay([
        _provider('b', distance: 300),
        _provider('a', distance: 200),
      ], matches: (_) => true);
      expect(ordered.map((p) => p.providerId), ['a', 'b']);
    });

    test('a matching busy card still ranks above a non-matching free one', () {
      final ordered = NearbyProvidersScreen.orderForDisplay([
        _provider('free-nonmatch', distance: 100, rating: 0, ratingCount: 0),
        _provider('busy-match', distance: 900, busy: true),
      ], matches: (p) => p.avgRating >= 4);
      expect(ordered.map((p) => p.providerId), ['busy-match', 'free-nonmatch']);
    });

    test('an empty list stays empty', () {
      expect(
        NearbyProvidersScreen.orderForDisplay([], matches: (_) => true),
        isEmpty,
      );
    });
  });
}

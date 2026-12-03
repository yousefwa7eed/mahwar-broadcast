/// بُناة معاملات RPC لشاشة المزوّدين القريبين.
///
/// PostgREST resolves an RPC by function name + argument names. The live
/// function uses unprefixed argument names (unlike the `p_…` order RPCs), so
/// the keys below must match it verbatim:
///
///   get_nearest_providers(user_lat double precision, user_lng double precision,
///     service_filter text DEFAULT NULL,
///     max_distance_meters double precision DEFAULT 20037508)
///
/// الافتراضي 20037508 = بلا حد مسافة (20261201153052). العميل يمرّر
/// [noDistanceLimitMeters] صراحةً، فالسقف متسق مع السيرفر.
///
/// Returns `location_updated_at` (timestamptz) among its columns.
/// `test/nearby_providers_params_test.dart` locks these keys.
library;

import '../../core/utils/distance.dart';

Map<String, dynamic> buildNearestProvidersParams({
  required double userLat,
  required double userLng,
  required String? serviceFilter,
  double maxDistanceMeters = noDistanceLimitMeters,
}) {
  return {
    'user_lat': userLat,
    'user_lng': userLng,
    'service_filter': serviceFilter,
    'max_distance_meters': maxDistanceMeters,
  };
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/order.dart';
import 'package:mahwar/features/sos/sos_api.dart';
import 'package:mahwar/features/sos/sos_params.dart';

Map<String, dynamic> _orderJson({
  String status = 'pending',
  String? providerId = 'prov-1',
  bool isSos = true,
}) {
  return {
    'id': 'order-1',
    'car_owner_id': 'owner-1',
    'provider_id': providerId,
    'service_type_id': 'tow',
    'status': status,
    'latitude': 30.05,
    'longitude': 31.23,
    'car_make': 'Fiat',
    'car_model': '128',
    'car_year': 1990,
    'is_sos': isSos,
    'sos_consent_at': isSos ? '2026-11-12T10:00:00Z' : null,
  };
}

void main() {
  group('sos params — PostgREST argument names', () {
    test('preview sends only the coordinates and the optional service', () {
      final params = buildSosPreviewParams(latitude: 30.05, longitude: 31.23);

      expect(params.keys.toSet(), {
        'p_latitude',
        'p_longitude',
        'p_service_type_id',
      });
      expect(params['p_latitude'], 30.05);
      expect(params['p_longitude'], 31.23);
      expect(params['p_service_type_id'], isNull);

      final targeted = buildSosPreviewParams(
        latitude: 30.05,
        longitude: 31.23,
        serviceTypeId: 'tire',
      );
      expect(targeted['p_service_type_id'], 'tire');
    });

    test('problem keys map to their emergency service types', () {
      expect(sosServiceForProblemKey(sosProblemFlatTire), 'tire');
      expect(sosServiceForProblemKey(sosProblemBattery), 'battery');
      expect(sosServiceForProblemKey(sosProblemEngine), 'mechanical');
      expect(sosServiceForProblemKey(sosProblemAccident), 'crane');
      // «أخرى» وغياب الاختيار: ونش — الاحتياط الشامل على الخادم أيضًا.
      expect(sosServiceForProblemKey(sosProblemOther), isNull);
      expect(sosServiceForProblemKey(null), isNull);
    });

    test('request_sos pins the six server arguments and trims text', () {
      final params = buildRequestSosParams(
        latitude: 30.05,
        longitude: 31.23,
        problem: '  بطارية  ',
        addressText: '  12 شارع النيل ',
        vehicleId: 'veh-1',
        serviceTypeId: 'battery',
      );

      expect(params.keys.toSet(), {
        'p_latitude',
        'p_longitude',
        'p_problem',
        'p_address_text',
        'p_vehicle_id',
        'p_service_type_id',
      });
      expect(params['p_problem'], 'بطارية');
      expect(params['p_address_text'], '12 شارع النيل');
      expect(params['p_vehicle_id'], 'veh-1');
      expect(params['p_service_type_id'], 'battery');
    });

    test('request_sos drops blank optional text instead of sending ""', () {
      final params = buildRequestSosParams(
        latitude: 30.05,
        longitude: 31.23,
        problem: '   ',
        addressText: '',
      );

      expect(params['p_problem'], isNull);
      expect(params['p_address_text'], isNull);
      expect(params['p_vehicle_id'], isNull);
      expect(params['p_service_type_id'], isNull);
    });

    test('single-order RPCs use p_order_id only', () {
      expect(buildSosStatusParams('order-1'), {'p_order_id': 'order-1'});
      expect(
        buildSosOrderActionParams('order-1'),
        {'p_order_id': 'order-1'},
      );
    });

    test('accept sends the optional ETA as p_eta_minutes', () {
      expect(
        buildSosAcceptParams(orderId: 'order-1', etaMinutes: 15),
        {'p_order_id': 'order-1', 'p_eta_minutes': 15},
      );
      expect(
        buildSosAcceptParams(orderId: 'order-1'),
        {'p_order_id': 'order-1', 'p_eta_minutes': null},
      );
    });

    test('fallback providers send the coordinates and optional service', () {
      final params = buildSosFallbackParams(
        latitude: 30.05,
        longitude: 31.23,
      );
      expect(params.keys.toSet(), {
        'p_latitude',
        'p_longitude',
        'p_service_type_id',
      });
      expect(params['p_service_type_id'], isNull);
    });

    test('server window and retry budget match the agreed product rules', () {
      expect(sosMaxAttempts, 2);
      expect(sosWindowSeconds, 120);
      expect(sosEtaOptions, [10, 15, 20, 30]);
    });

    test('ETA validation accepts the chips and rejects nonsense', () {
      expect(isValidSosEta(null), isTrue);
      for (final minutes in sosEtaOptions) {
        expect(isValidSosEta(minutes), isTrue);
      }
      expect(isValidSosEta(0), isFalse);
      expect(isValidSosEta(181), isFalse);
    });
  });

  group('Order SOS fields', () {
    test('parses is_sos and sos_consent_at', () {
      final order = Order.fromJson(_orderJson());

      expect(order.isSos, isTrue);
      expect(order.sosConsentAt, isNotNull);
    });

    test('non-SOS orders default to false and a null consent stamp', () {
      final order = Order.fromJson(_orderJson(isSos: false));

      expect(order.isSos, isFalse);
      expect(order.sosConsentAt, isNull);
    });
  });

  group('SosStatusSnapshot', () {
    test('searching: pending with an assigned provider', () {
      final snapshot = SosStatusSnapshot.fromJson({
        'order': _orderJson(),
        'dispatch': {
          'attempt': 1,
          'attempts_max': 2,
          'outcome': 'pending',
          'window_seconds': 120,
          'seconds_left': 87,
        },
        'provider': {
          'id': 'prov-1',
          'full_name': 'أحمد',
          'workshop_name': 'ونش النيل',
          'distance_meters': 2400,
          'completed_orders': 31,
        },
        'fallback': [
          {'full_name': 'ونش آخر', 'phone_number': '01000000000'},
          {'full_name': 'بلا رقم', 'phone_number': ''},
        ],
      });

      expect(snapshot.isSearching, isTrue);
      expect(snapshot.isAccepted, isFalse);
      expect(snapshot.isFailed, isFalse);
      expect(snapshot.dispatch?.attempt, 1);
      expect(snapshot.dispatch?.attemptsMax, 2);
      expect(snapshot.dispatch?.secondsLeft, 87);
      expect(snapshot.provider?.displayName, 'ونش النيل');
      expect(snapshot.provider?.completedOrders, 31);
      // الصفوف بلا رقم لا تُعرض: لا فائدة من رقم فارغ كخيار أخير.
      expect(snapshot.fallback.length, 1);
    });

    test('accepted: confirmed order with the provider phone released', () {
      final snapshot = SosStatusSnapshot.fromJson({
        'order': _orderJson(status: 'confirmed'),
        'provider': {'id': 'prov-1', 'phone_number': '01011112222'},
      });

      expect(snapshot.isAccepted, isTrue);
      expect(snapshot.isSearching, isFalse);
      expect(snapshot.provider?.phoneNumber, '01011112222');
    });

    test('failed: cancelled order is final', () {
      final snapshot = SosStatusSnapshot.fromJson({
        'order': _orderJson(status: 'cancelled', providerId: null),
        'fallback': <dynamic>[],
      });

      expect(snapshot.isFailed, isTrue);
      expect(snapshot.isSearching, isFalse);
    });

    test('rejects a payload without an order instead of inventing one', () {
      expect(
        () => SosStatusSnapshot.fromJson(const {'dispatch': null}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('SosPreview', () {
    test('reads the chosen provider, window and retry budget', () {
      final preview = SosPreview.fromJson({
        'provider': {
          'id': 'prov-9',
          'avg_rating': 4.6,
          'rating_count': 12,
          'eta_minutes': 15,
        },
        'window_seconds': 120,
        'attempts_max': 2,
      });

      expect(preview.provider?.id, 'prov-9');
      expect(preview.provider?.avgRating, 4.6);
      expect(preview.provider?.ratingCount, 12);
      expect(preview.provider?.etaMinutes, 15);
      expect(preview.windowSeconds, 120);
      expect(preview.attemptsMax, 2);
      expect(preview.fallback, isEmpty);
    });

    test('no provider keeps the window defaults', () {
      final preview = SosPreview.fromJson(const {});

      expect(preview.provider, isNull);
      expect(preview.windowSeconds, sosWindowSeconds);
      expect(preview.attemptsMax, sosMaxAttempts);
    });
  });
}

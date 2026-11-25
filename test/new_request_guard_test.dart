import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/service_request/new_request_guard.dart';

void main() {
  const carA = 'vehicle-a';
  const carB = 'vehicle-b';

  ActiveOrderRow order(String id, String? vehicleId, {bool isSos = false}) {
    return ActiveOrderRow(id: id, vehicleId: vehicleId, isSos: isSos);
  }

  group('evaluateNewRequest', () {
    test('allows the first request', () {
      expect(
        evaluateNewRequest(activeOrders: const [], vehicleId: carA),
        NewRequestBlock.none,
      );
    });

    test('blocks the same vehicle even with one active order', () {
      expect(
        evaluateNewRequest(
          activeOrders: [order('o1', carA)],
          vehicleId: carA,
        ),
        NewRequestBlock.sameVehicle,
      );
    });

    test('allows a second car while another car is active', () {
      expect(
        evaluateNewRequest(
          activeOrders: [order('o1', carA)],
          vehicleId: carB,
        ),
        NewRequestBlock.none,
      );
    });

    test('blocks at the server limit for a different car', () {
      expect(
        evaluateNewRequest(
          activeOrders: [order('o1', carA), order('o2', carB)],
          vehicleId: 'vehicle-c',
        ),
        NewRequestBlock.limit,
      );
    });

    test('same-vehicle wins over the limit', () {
      expect(
        evaluateNewRequest(
          activeOrders: [order('o1', carA), order('o2', carB)],
          vehicleId: carA,
        ),
        NewRequestBlock.sameVehicle,
      );
    });

    test('respects a custom maxActive', () {
      expect(
        evaluateNewRequest(
          activeOrders: [order('o1', carA)],
          vehicleId: carB,
          maxActive: 1,
        ),
        NewRequestBlock.limit,
      );
    });
  });

  group('activeOrderForVehicle', () {
    test('returns the matching order', () {
      final match = activeOrderForVehicle(
        [order('o1', carB), order('o2', carA, isSos: true)],
        carA,
      );
      expect(match?.id, 'o2');
      expect(match?.isSos, isTrue);
    });

    test('returns null when no order matches', () {
      expect(activeOrderForVehicle([order('o1', carB)], carA), isNull);
    });
  });

  test('parses a lightweight orders row', () {
    final row = ActiveOrderRow.fromJson({
      'id': 'abc',
      'vehicle_id': carA,
      'is_sos': true,
    });
    expect(row.id, 'abc');
    expect(row.vehicleId, carA);
    expect(row.isSos, isTrue);
  });
}

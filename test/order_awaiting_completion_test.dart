import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/order.dart';

Order _order({
  OrderStatus status = OrderStatus.awaitingCompletion,
  DateTime? completionRequestedAt,
}) {
  return Order(
    id: 'order-1',
    carOwnerId: 'owner-1',
    providerId: 'prov-1',
    serviceTypeId: 'crane',
    status: status,
    latitude: 30.0,
    longitude: 31.0,
    carMake: 'Toyota',
    carModel: 'Corolla',
    carYear: 2020,
    completionRequestedAt: completionRequestedAt,
  );
}

void main() {
  group('OrderStatus.awaitingCompletion', () {
    test('parses the new wire value', () {
      final order = Order.fromJson({
        'id': 'order-1',
        'car_owner_id': 'owner-1',
        'provider_id': 'prov-1',
        'service_type_id': 'crane',
        'status': 'awaiting_completion',
        'latitude': 30.0,
        'longitude': 31.0,
        'car_make': 'Toyota',
        'car_model': 'Corolla',
        'car_year': 2020,
        'completion_requested_at': '2026-11-30T10:00:00Z',
      });
      expect(order.status, OrderStatus.awaitingCompletion);
      expect(order.isAwaitingCompletion, isTrue);
      expect(
        order.completionRequestedAt,
        DateTime.parse('2026-11-30T10:00:00Z'),
      );
    });

    test('is not finalized — the owner still has to close it', () {
      expect(_order().isFinalized, isFalse);
    });

    test('keeps the home tracking card visible', () {
      expect(_order().showsActiveOrderCard, isTrue);
    });
  });

  group('Order.isCompletionOverdue', () {
    test('false right after the provider finished', () {
      expect(
        _order(
          completionRequestedAt: DateTime.now().subtract(
            const Duration(minutes: 30),
          ),
        ).isCompletionOverdue,
        isFalse,
      );
    });

    test('true after an hour of owner silence', () {
      expect(
        _order(
          completionRequestedAt: DateTime.now().subtract(
            const Duration(hours: 1, minutes: 5),
          ),
        ).isCompletionOverdue,
        isTrue,
      );
    });

    test('false for a confirmed order regardless of the timestamp', () {
      expect(
        _order(
          status: OrderStatus.confirmed,
          completionRequestedAt: DateTime.now().subtract(
            const Duration(hours: 3),
          ),
        ).isCompletionOverdue,
        isFalse,
      );
    });

    test('false when the request timestamp is missing', () {
      expect(_order().isCompletionOverdue, isFalse);
    });
  });
}

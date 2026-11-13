import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/price_revision/price_revision_params.dart';

void main() {
  group('buildProviderPriceChangeParams', () {
    test('contains exactly the server argument names', () {
      final params = buildProviderPriceChangeParams(
        orderId: 'order-1',
        newPrice: 450,
        reason: 'الضربة في الإطار',
      );

      expect(params.keys.toSet(), {
        'p_order_id',
        'p_new_price',
        'p_reason',
        'p_attachments',
      });
      expect(params['p_order_id'], 'order-1');
      expect(params['p_new_price'], 450);
      expect(params['p_reason'], 'الضربة في الإطار');
    });

    test('sends null attachments when the list is empty or missing', () {
      final empty = buildProviderPriceChangeParams(
        orderId: 'order-1',
        newPrice: 450,
        reason: 'سبب',
        attachments: const [],
      );
      expect(empty['p_attachments'], isNull);

      final missing = buildProviderPriceChangeParams(
        orderId: 'order-1',
        newPrice: 450,
        reason: 'سبب',
      );
      expect(missing['p_attachments'], isNull);
    });

    test('trims the reason and forwards attachments as-is', () {
      final params = buildProviderPriceChangeParams(
        orderId: 'order-1',
        newPrice: 12.5,
        reason: '  قطع غيار إضافية  ',
        attachments: const ['https://cdn/a.jpg', 'https://cdn/b.jpg'],
      );

      expect(params['p_reason'], 'قطع غيار إضافية');
      expect(params['p_attachments'], [
        'https://cdn/a.jpg',
        'https://cdn/b.jpg',
      ]);
    });
  });

  group('owner and provider decision params', () {
    test('owner_respond_price_change uses revision id + boolean', () {
      final approve = buildOwnerRespondPriceChangeParams(
        revisionId: 'rev-1',
        approve: true,
      );
      expect(approve, {'p_revision_id': 'rev-1', 'p_approve': true});

      final reject = buildOwnerRespondPriceChangeParams(
        revisionId: 'rev-1',
        approve: false,
      );
      expect(reject, {'p_revision_id': 'rev-1', 'p_approve': false});
    });

    test('provider_decide_after_rejection keys on the order, not the revision',
        () {
      final params = buildProviderRevisionDecisionParams(
        orderId: 'order-1',
        choice: 'withdraw',
      );
      expect(params, {'p_order_id': 'order-1', 'p_choice': 'withdraw'});
    });

    test('get_order_price_revision takes only the order id', () {
      final params = buildGetOrderPriceRevisionParams(orderId: 'order-1');
      expect(params, {'p_order_id': 'order-1'});
    });
  });

  group('local validation', () {
    test('price must be positive and different from the current price', () {
      expect(isValidRevisionPrice(null, 100), isFalse);
      expect(isValidRevisionPrice(0, 100), isFalse);
      expect(isValidRevisionPrice(-5, 100), isFalse);
      expect(isValidRevisionPrice(100, 100), isFalse);
      expect(isValidRevisionPrice(150, 100), isTrue);
    });

    test('reason needs at least 3 non-space characters', () {
      expect(isValidRevisionReason(''), isFalse);
      expect(isValidRevisionReason('  أ '), isFalse);
      expect(isValidRevisionReason('  عطل '), isTrue);
    });
  });

  test('attachment path stays under orders/<ownerId>/ for the cleanup job', () {
    final path = priceRevisionAttachmentPath(
      ownerId: 'owner-1',
      index: 2,
      extension: 'jpg',
    );

    expect(path, startsWith('orders/owner-1/revision_'));
    expect(path, endsWith('_2.jpg'));
  });
}

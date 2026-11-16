import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/request_tracking/offer_rejection_params.dart';

void main() {
  group('buildRecordOfferRejectionParams', () {
    test('uses exactly the server argument names', () {
      final params = buildRecordOfferRejectionParams(
        orderId: 'order-1',
        kind: 'offer',
        reasonCode: 'price_high',
      );

      expect(params.keys.toSet(), {
        'p_order_id',
        'p_kind',
        'p_reason_code',
        'p_note',
      });
      expect(params['p_order_id'], 'order-1');
      expect(params['p_kind'], 'offer');
      expect(params['p_reason_code'], 'price_high');
      expect(params['p_note'], isNull);
    });

    test('empty or whitespace note is sent as null, not an empty string', () {
      expect(
        buildRecordOfferRejectionParams(
          orderId: 'order-1',
          kind: 'revision',
          note: '   ',
        )['p_note'],
        isNull,
      );
      expect(
        buildRecordOfferRejectionParams(
          orderId: 'order-1',
          kind: 'revision',
        )['p_note'],
        isNull,
      );
    });

    test('trims the note and keeps an empty reason code as null', () {
      final params = buildRecordOfferRejectionParams(
        orderId: 'order-1',
        kind: 'revision',
        reasonCode: '',
        note: '  السعر أعلى من السوق  ',
      );

      expect(params['p_reason_code'], isNull);
      expect(params['p_note'], 'السعر أعلى من السوق');
    });

    test('all reason codes offered in the sheet are in the server whitelist',
        () {
      expect(
        offerRejectionReasonCodes,
        {'price_high', 'ratings_low', 'duration_long', 'distance_far', 'other'},
      );
    });
  });
}

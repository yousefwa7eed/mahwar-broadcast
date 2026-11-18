import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/user_block_params.dart';

void main() {
  group('buildBlockUserParams', () {
    test('always carries the target and both reason keys', () {
      final params = buildBlockUserParams(targetId: 'prov-1');

      expect(params.keys.toSet(), {
        'p_target',
        'p_reason_code',
        'p_reason_text',
      });
      expect(params['p_target'], 'prov-1');
      expect(params['p_reason_code'], isNull);
      expect(params['p_reason_text'], isNull);
    });

    test('passes a chosen code and trimmed free text through', () {
      final params = buildBlockUserParams(
        targetId: 'prov-1',
        reasonCode: 'no_show',
        reasonText: '  اتأخر ساعتين  ',
      );

      expect(params['p_reason_code'], 'no_show');
      expect(params['p_reason_text'], 'اتأخر ساعتين');
    });

    test('normalises blank reason fields to null', () {
      final params = buildBlockUserParams(
        targetId: 'prov-1',
        reasonCode: '   ',
        reasonText: '   ',
      );

      expect(params['p_reason_code'], isNull);
      expect(params['p_reason_text'], isNull);
    });

    test('the code list matches the server CHECK constraint', () {
      expect(blockReasonCodes, {
        'behavior',
        'no_show',
        'price_dispute',
        'quality',
        'spam',
        'safety',
        'other',
      });
      expect(blockReasonTextMaxLength, 300);
    });
  });
}

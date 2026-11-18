import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/auth/account_exit_params.dart';

void main() {
  test('مفتاحا السبب حاضرون دائمًا حتى لو فارغين (عقد الخادم)', () {
    final body = buildAccountExitBody(otp: '123456');
    expect(body.keys.toSet(), {'otp', 'reason_code', 'reason_text'});
    expect(body['otp'], '123456');
    expect(body['reason_code'], isNull);
    expect(body['reason_text'], isNull);
  });

  test('السبب والنص يُمرَّران مقصوصَي الأطراف', () {
    final body = buildAccountExitBody(
      otp: '654321',
      reasonCode: ' too_expensive ',
      reasonText: '  غالي  ',
    );
    expect(body['reason_code'], 'too_expensive');
    expect(body['reason_text'], 'غالي');
  });

  test('النص الفارغ أو المسافات فقط يصبح null لا سلسلة فارغة', () {
    final body = buildAccountExitBody(
      otp: '000000',
      reasonCode: '',
      reasonText: '   ',
    );
    expect(body['reason_code'], isNull);
    expect(body['reason_text'], isNull);
  });

  test('قائمة الأكواد وحدّ الطول مطابقان لقيد الخادم', () {
    expect(accountExitReasonCodes, {
      'not_using',
      'too_expensive',
      'bad_experience',
      'privacy',
      'duplicate',
      'other',
    });
    expect(accountExitReasonTextMaxLength, 300);
  });
}

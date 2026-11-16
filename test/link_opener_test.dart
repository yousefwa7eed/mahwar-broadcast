import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/utils/link_opener.dart';

void main() {
  test('يرفض المخططات غير http/https قبل أي محاولة فتح', () async {
    // الهاتف والخرائط تبقى على مسار الخروج الخارجي المُصرّح به.
    expect(await LinkOpener.openInApp('tel:+201000000000'), isFalse);
    expect(await LinkOpener.openInApp('geo:30.0444,31.2357'), isFalse);
    expect(await LinkOpener.openInApp('not a url'), isFalse);
    expect(await LinkOpener.openInApp(''), isFalse);
  });
}

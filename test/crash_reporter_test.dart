import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/crash_reporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('التقارير تبقى معطّلة في وضع التصحيح', () async {
    await CrashReporter.start();
    expect(CrashReporter.isActive, isFalse);
  });

  test('تسجيل خطأ غير قاتل بلا تفعيل لا يرمي', () {
    expect(
      () => CrashReporter.recordNonFatal(
        StateError('x'),
        StackTrace.current,
        reason: 'test',
      ),
      returnsNormally,
    );
  });
}

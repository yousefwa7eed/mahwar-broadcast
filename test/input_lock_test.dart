// قفل الإدخال العام (بند 7): يقفل أثناء تنفيذ الإجراء، ويُفرج عنه دائماً —
// نجاحاً أو فشلاً — ولا يتراكم مع النداءات المتداخلة.

import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/services/input_lock.dart';

void main() {
  final lock = InputLock.instance;

  setUp(lock.reset);
  tearDown(lock.reset);

  test('يقفل أثناء التنفيذ ويُفرج بعده', () async {
    expect(lock.locked.value, isFalse);
    var sawLockedInside = false;
    await lock.run(() async {
      sawLockedInside = lock.locked.value;
    });
    expect(sawLockedInside, isTrue);
    expect(lock.locked.value, isFalse);
  });

  test('يُفرج القفل حتى لو فشل الإجراء', () async {
    await expectLater(
      lock.run<void>(() async => throw StateError('boom')),
      throwsStateError,
    );
    expect(lock.locked.value, isFalse);
  });

  test('النداء المتداخل لا يفك القفل قبل انتهاء الخارجي', () async {
    var releasedTooEarly = false;
    await lock.run(() async {
      await lock.run(() async {});
      releasedTooEarly = !lock.locked.value;
    });
    expect(releasedTooEarly, isFalse);
    expect(lock.locked.value, isFalse);
  });

  test('سقف الأمان يُفرج القفل بعد ٣٠ ثانية', () {
    expect(InputLock.safetyCap, const Duration(seconds: 30));
  });
}

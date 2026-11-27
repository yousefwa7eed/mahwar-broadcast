import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/config/rpc_catalog.dart';

/// يحمي عقد الـ RPC بين العميل والقاعدة: كل استدعاء في `lib/` لازم يكون
/// معلنًا في [kClientRpcNames] والعكس — فأي إضافة أو إزالة تمر بمراجعة صريحة.
void main() {
  test('كل استدعاءات rpc في lib معلنة في الكتالوج ولا يوجد زائد', () {
    final pattern = RegExp(r"\.rpc\(\s*'([a-z0-9_]+)'");
    final used = <String>{};

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final match in pattern.allMatches(entity.readAsStringSync())) {
        used.add(match.group(1)!);
      }
    }

    expect(used, isNotEmpty);
    expect(
      used.difference(kClientRpcNames),
      isEmpty,
      reason: 'دوال مستدعاة غير معلنة — أضفها إلى kClientRpcNames بعد '
          'التحقق من توقيعها في القاعدة الحية',
    );
    expect(
      kClientRpcNames.difference(used),
      isEmpty,
      reason: 'أسماء معلنة بلا استدعاء — احذفها من kClientRpcNames',
    );
  });
}

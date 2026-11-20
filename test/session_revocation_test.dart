import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/auth/session_revocation.dart';

void main() {
  group('isRevocationSignalForSession', () {
    test('لا إشارة → الجلسة سليمة', () {
      expect(
        isRevocationSignalForSession(null, DateTime.utc(2026, 11, 19, 21, 45)),
        isFalse,
      );
    });

    test('إشارة أحدث من بداية الجلسة → الجلسة مُبطلة', () {
      // حظر وقع بعد بدء الجلسة: الحالة الحقيقية التي يجب أن تُخرج فورًا.
      final issuedAt = DateTime.utc(2026, 11, 19, 21, 0);
      expect(
        isRevocationSignalForSession(
          '2026-11-19T21:05:00.000000+00:00',
          issuedAt,
        ),
        isTrue,
      );
    });

    test('إشارة أقدم من بداية الجلسة → تُتجاهل', () {
      // حظر مؤقت انتهى ثم دخل المستخدم من جديد: القيمة القديمة باقية في العمود
      // ولا يجوز أن تطرده. هذه هي الحالة التي كانت تسبب الخروج الفوري.
      final issuedAt = DateTime.utc(2026, 11, 19, 21, 45, 14);
      expect(
        isRevocationSignalForSession(
          '2026-11-18T20:01:53.691272+00:00',
          issuedAt,
        ),
        isFalse,
      );
    });

    test('إشارة تساوي بداية الجلسة بالثانية → ليست إبطالًا', () {
      final issuedAt = DateTime.utc(2026, 11, 19, 21, 45, 14);
      expect(
        isRevocationSignalForSession('2026-11-19T21:45:14.000Z', issuedAt),
        isFalse,
      );
    });

    test('قيمة غير قابلة للقراءة → إبطال احتياطي', () {
      expect(
        isRevocationSignalForSession('not-a-date', DateTime.utc(2026, 11, 19)),
        isTrue,
      );
    });

    test('بدون مرجع زمني للجلسة → إبطال احتياطي', () {
      expect(
        isRevocationSignalForSession(
          '2026-11-19T21:05:00.000000+00:00',
          null,
        ),
        isTrue,
      );
    });
  });
}

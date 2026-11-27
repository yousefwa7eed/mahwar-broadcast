import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/provider_verification_service.dart';

void main() {
  group('ProviderVerificationService.isVerifiedSince', () {
    final now = DateTime.utc(2026, 11, 26, 12);

    test('مزوّد مسجّل من أكثر من يومين = موثّق', () {
      expect(
        ProviderVerificationService.isVerifiedSince(
          DateTime.utc(2026, 11, 24, 11, 59),
          now,
        ),
        isTrue,
      );
    });

    test('عند اليومين بالضبط = موثّق', () {
      expect(
        ProviderVerificationService.isVerifiedSince(
          DateTime.utc(2026, 11, 24, 12),
          now,
        ),
        isTrue,
      );
    });

    test('أقل من يومين = غير موثّق بعد', () {
      expect(
        ProviderVerificationService.isVerifiedSince(
          DateTime.utc(2026, 11, 24, 12, 1),
          now,
        ),
        isFalse,
      );
      expect(
        ProviderVerificationService.isVerifiedSince(
          DateTime.utc(2026, 11, 26, 11),
          now,
        ),
        isFalse,
      );
    });

    test('تاريخ غائب أو صف غير موجود = غير موثّق', () {
      expect(ProviderVerificationService.isVerifiedSince(null, now), isFalse);
    });

    test('التوقيت يُطبَّع إلى UTC قبل المقارنة', () {
      // 2026-11-24 14:00 بتوقيت القاهرة (+2) = 12:00 UTC → موثّق بالضبط.
      final cairo = DateTime.parse('2026-11-24T14:00:00+02:00');
      expect(
        ProviderVerificationService.isVerifiedSince(cairo, now),
        isTrue,
      );
    });

    test('isVerified بمعرّف غير مُحمَّل يعيد false بلا استثناء', () {
      expect(
        ProviderVerificationService.instance.isVerified('unknown-id', now: now),
        isFalse,
      );
      expect(ProviderVerificationService.instance.isVerified(null), isFalse);
    });
  });
}

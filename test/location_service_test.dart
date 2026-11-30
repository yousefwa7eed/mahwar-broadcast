import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/location_service.dart';

void main() {
  final now = DateTime(2026, 10, 13, 12, 0, 0);

  group('LocationService.isFreshEnough', () {
    test('accepts any timestamp when maxAge is null (current behavior)', () {
      expect(LocationService.isFreshEnough(null, null, now: now), isTrue);
      expect(
        LocationService.isFreshEnough(
          now.subtract(const Duration(hours: 5)),
          null,
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects a null timestamp when an age limit is set', () {
      expect(
        LocationService.isFreshEnough(
          null,
          const Duration(minutes: 10),
          now: now,
        ),
        isFalse,
      );
    });

    test('accepts a timestamp exactly at the limit', () {
      expect(
        LocationService.isFreshEnough(
          now.subtract(const Duration(minutes: 10)),
          const Duration(minutes: 10),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects a timestamp just beyond the limit', () {
      expect(
        LocationService.isFreshEnough(
          now.subtract(const Duration(minutes: 10, seconds: 1)),
          const Duration(minutes: 10),
          now: now,
        ),
        isFalse,
      );
    });

    test('accepts a very recent timestamp', () {
      expect(
        LocationService.isFreshEnough(
          now.subtract(const Duration(seconds: 30)),
          const Duration(minutes: 10),
          now: now,
        ),
        isTrue,
      );
    });

    test('rejects a future timestamp beyond tolerance (clock skew)', () {
      expect(
        LocationService.isFreshEnough(
          now.add(const Duration(minutes: 11)),
          const Duration(minutes: 10),
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('LocationService.isClearlyWorseAccuracy', () {
    test('accepts an improvement regardless of magnitude', () {
      expect(LocationService.isClearlyWorseAccuracy(200, 40), isFalse);
      expect(LocationService.isClearlyWorseAccuracy(30, 30), isFalse);
    });

    test('rejects a fix that is both 50%+ worse and 20m+ worse', () {
      expect(LocationService.isClearlyWorseAccuracy(30, 60), isTrue);
      expect(LocationService.isClearlyWorseAccuracy(40, 90), isTrue);
    });

    test('tolerates moderate noise (50% worse but only 15m)', () {
      expect(LocationService.isClearlyWorseAccuracy(30, 45), isFalse);
    });

    test('tolerates a 20m+ loss on very coarse fixes (under 50%)', () {
      expect(LocationService.isClearlyWorseAccuracy(500, 550), isFalse);
    });
  });

  // العنوان المعروض للمستخدم لازم يكون أسماء مفهومة — لا إحداثيات ولا أكواد.
  group('LocationService.composeAddress', () {
    test('يبني عنواناً بأسماء عربية بترتيب من الأقرب للأبعد', () {
      expect(
        LocationService.composeAddress(['شارع 9', 'المعادي', 'القاهرة', 'مصر']),
        'شارع 9، المعادي، القاهرة',
      );
    });

    test('يتجاهل الإحداثيات والأكواد الفنية التي لا تحتوي حروفاً', () {
      expect(
        LocationService.composeAddress([
          '30.044400, 31.235700',
          'MX4V+8Q',
          '25214',
          'المعادي',
          'القاهرة',
        ]),
        'المعادي، القاهرة',
      );
    });

    test('يزيل التكرار بغض النظر عن حالة الأحرف', () {
      expect(
        LocationService.composeAddress(['Cairo', 'cairo', 'Giza']),
        'Cairo، Giza',
      );
    });

    test('يعيد نصاً فارغاً إن لم يتبقَّ أي اسم صالح', () {
      expect(
        LocationService.composeAddress([
          '30.044400, 31.235700',
          '',
          null,
          '  ',
        ]),
        '',
      );
    });
  });
}

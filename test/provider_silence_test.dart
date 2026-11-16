// اختبارات منطق «صمت المزوّد» النقي (7 دقائق تحذير / 15 دقيقة إلغاء).
//
// الأرقام هنا يجب أن تُطابق حرفيًا ما في
// supabase/migrations/*_revert_unresponsive_auto_close.sql وبقية
// flag_stalled_provider_orders (5 / 7 / 15 دقيقة) — الاختبار يثبّتها كلها
// في مكان واحد.

import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/utils/provider_silence.dart';

void main() {
  final now = DateTime.utc(2026, 11, 13, 12, 0, 0);

  DateTime before(Duration d) => now.subtract(d);

  test('العتبات 5 و7 و15 دقيقة، ومهلة المنبّه 7', () {
    expect(ProviderSilence.firstNudge, const Duration(minutes: 5));
    expect(ProviderSilence.ownerWarning, const Duration(minutes: 7));
    expect(ProviderSilence.ownerCanCancel, const Duration(minutes: 15));
    expect(ProviderSilence.localAlarm, const Duration(minutes: 7));
  });

  group('since', () {
    test('يأخذ آخر نقطة موقع كمرجع حتى لو عرفنا التأكيد', () {
      expect(
        ProviderSilence.since(
          lastLocationAt: before(const Duration(minutes: 2)),
          confirmedAt: before(const Duration(minutes: 40)),
          now: now,
        ),
        const Duration(minutes: 2),
      );
    });

    test('بلا نقطة موقع يقيس من لحظة التأكيد', () {
      expect(
        ProviderSilence.since(
          confirmedAt: before(const Duration(minutes: 9)),
          now: now,
        ),
        const Duration(minutes: 9),
      );
    });

    test('بلا مرجع أصلاً يعيد صفرًا', () {
      expect(ProviderSilence.since(now: now), Duration.zero);
    });

    test('ساعة جهاز متقدمة على الخادم تُقصّ إلى صفر', () {
      expect(
        ProviderSilence.since(
          lastLocationAt: now.add(const Duration(minutes: 3)),
          now: now,
        ),
        Duration.zero,
      );
    });
  });

  group('warnsOwner (7 دقائق)', () {
    test('ست دقائق صمت لا تحذّر', () {
      expect(
        ProviderSilence.warnsOwner(
          lastLocationAt: before(const Duration(minutes: 6)),
          now: now,
        ),
        isFalse,
      );
    });

    test('سبع دقائق بالضبط تحذّر', () {
      expect(
        ProviderSilence.warnsOwner(
          lastLocationAt: before(const Duration(minutes: 7)),
          now: now,
        ),
        isTrue,
      );
    });

    test('بلا نقطة موقع من التأكيد: 7 دقائق تحذّر و6 لا', () {
      expect(
        ProviderSilence.warnsOwner(
          confirmedAt: before(const Duration(minutes: 7)),
          now: now,
        ),
        isTrue,
      );
      expect(
        ProviderSilence.warnsOwner(
          confirmedAt: before(const Duration(minutes: 6)),
          now: now,
        ),
        isFalse,
      );
    });

    test('نقطة حديثة تُلغي التحذير ولو تأخر التأكيد ساعة', () {
      expect(
        ProviderSilence.warnsOwner(
          lastLocationAt: before(const Duration(minutes: 1)),
          confirmedAt: before(const Duration(hours: 1)),
          now: now,
        ),
        isFalse,
      );
    });
  });

  group('allowsOwnerCancel (15 دقيقة)', () {
    test('أربع عشرة دقيقة صمت لا تسمح بالإلغاء', () {
      expect(
        ProviderSilence.allowsOwnerCancel(
          lastLocationAt: before(const Duration(minutes: 14)),
          now: now,
        ),
        isFalse,
      );
    });

    test('خمس عشرة دقيقة بالضبط تسمح بالإلغاء', () {
      expect(
        ProviderSilence.allowsOwnerCancel(
          lastLocationAt: before(const Duration(minutes: 15)),
          now: now,
        ),
        isTrue,
      );
    });

    test('بلا نقطة موقع من التأكيد: 15 دقيقة تسمح', () {
      expect(
        ProviderSilence.allowsOwnerCancel(
          confirmedAt: before(const Duration(minutes: 15)),
          now: now,
        ),
        isTrue,
      );
    });
  });

}

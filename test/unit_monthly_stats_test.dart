import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/org_dashboard/org_dashboard_data.dart';

void main() {
  test('UnitMonthStatsBundle يقرأ أرقام JSON القادمة كنصوص', () {
    final bundle = UnitMonthStatsBundle.fromJson({
      'month': '2026-12',
      'units': [
        {
          'unit_id': 'u1',
          'label': 'وحدة ١',
          'status': 'active',
          'is_online': true,
          'driver_name': 'سواق',
          'vehicle_label': 'تويوتا هايلكس',
          'offers_total': '6',
          'offers_auto': 4,
          'offers_manual': '2',
          'offers_accepted': 3,
          'offers_rejected': 2,
          'offers_expired': 1,
          'orders_completed': 3,
          'revenue': '150.0',
          'orders_cancelled': 1,
        },
      ],
    });

    expect(bundle.month, '2026-12');
    final stats = bundle.forUnit('u1');
    expect(stats, isNotNull);
    expect(stats!.offersTotal, 6);
    expect(stats.offersAuto, 4);
    expect(stats.offersManual, 2);
    expect(stats.revenue, 150);
    expect(stats.ordersCancelled, 1);
    // 3 قبول من 6 ردود (3+2+1)
    expect(stats.acceptanceRate, closeTo(0.5, 0.0001));
    expect(bundle.forUnit('missing'), isNull);
  });

  test('acceptanceRate بلا ردود = null (مافيش نسبة على وحدة لسه مربدتش)', () {
    final stats = UnitMonthlyStats.fromJson({
      'unit_id': 'u2',
      'offers_total': 2,
      'offers_accepted': 0,
      'offers_rejected': 0,
      'offers_expired': 0,
    });
    expect(stats.acceptanceRate, isNull);
    expect(stats.revenue, 0);
  });

  test('شكل JSON غير متوقع لا يرمي', () {
    final bundle = UnitMonthStatsBundle.fromJson({'units': 'bad'});
    expect(bundle.month, '');
    expect(bundle.units, isEmpty);
  });
}

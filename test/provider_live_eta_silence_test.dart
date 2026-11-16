// تحذير الصمت في بطاقة موقع المزوّد: يظهر بعد 7 دقائق بلا أي نقطة موقع،
// ولا يوجد عدّاد إغلاق تلقائي بعد إلغائه من الخادم.
//
// البطاقة في الاختبار بلا Supabase مبدئي (لا تحميل ولا اشتراك حي)، وتبني
// تحذير الصمت من confirmedAt وحده.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/features/request_tracking/widgets/provider_live_eta_card.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('صمت 7 دقائق → تحذير «لا توجد إشارة» بلا عدّاد', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ProviderLiveEtaCard(
          orderId: '00000000-0000-0000-0000-000000000001',
          destinationLat: 30.0,
          destinationLng: 31.0,
          confirmedAt: DateTime.now().subtract(const Duration(minutes: 7)),
        ),
      ),
    );

    expect(find.byIcon(Icons.location_off_rounded), findsOneWidget);
    expect(
      find.text('لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'),
      findsOneWidget,
    );
    expect(find.textContaining('هيتقفل'), findsNothing);
    expect(find.byIcon(Icons.timer_outlined), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('صمت 6 دقائق → لا تحذير', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ProviderLiveEtaCard(
          orderId: '00000000-0000-0000-0000-000000000001',
          destinationLat: 30.0,
          destinationLng: 31.0,
          confirmedAt: DateTime.now().subtract(const Duration(minutes: 6)),
        ),
      ),
    );

    expect(find.byIcon(Icons.location_off_rounded), findsNothing);
    expect(find.text('لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('النسخة المصغّرة تعرض سطر التحذير وحده', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ProviderLiveEtaCard(
          orderId: '00000000-0000-0000-0000-000000000001',
          destinationLat: 30.0,
          destinationLng: 31.0,
          confirmedAt: DateTime.now().subtract(const Duration(minutes: 7)),
          compact: true,
        ),
      ),
    );

    expect(find.byIcon(Icons.location_off_rounded), findsOneWidget);
    expect(find.byIcon(Icons.timer_outlined), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}

// اختبارات بانر المزوّد داخل التطبيق أثناء الطلب المؤكَّد.
//
// البانر يقرأ ثلاث ValueListenables من ProviderOrderLocationSharer ولا يلمس
// Geolocator إلا عند الضغط على «تفعيل الموقع» — لذلك يعمل في اختبار الودجت
// بلا أي plugin.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/features/provider_home/widgets/provider_location_alert_card.dart';

void main() {
  Widget host({
    required ValueListenable<DateTime?> lastSentAt,
    required ValueListenable<bool> blocked,
    required ValueListenable<bool> sharing,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: ProviderLocationAlertCard(
          lastSentAt: lastSentAt,
          blocked: blocked,
          sharing: sharing,
        ),
      ),
    );
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('لا يُرسل الموقع أصلاً (sharing=false) → لا شيء', (tester) async {
    await tester.pumpWidget(
      host(
        lastSentAt: ValueNotifier<DateTime?>(null),
        blocked: ValueNotifier(false),
        sharing: ValueNotifier(false),
      ),
    );

    expect(find.byType(TextButton), findsNothing);
    expect(
      find.text('لم نستلم موقعك بعد — لن تتمكّن من إتمام الطلب قبل إرساله.'),
      findsNothing,
    );

    await dispose(tester);
  });

  testWidgets('بدء المشاركة بلا أي إرسال بعد → «لم نستلم موقعك بعد»',
      (tester) async {
    await tester.pumpWidget(
      host(
        lastSentAt: ValueNotifier<DateTime?>(null),
        blocked: ValueNotifier(false),
        sharing: ValueNotifier(true),
      ),
    );

    expect(
      find.text('لم نستلم موقعك بعد — لن تتمكّن من إتمام الطلب قبل إرساله.'),
      findsOneWidget,
    );
    expect(find.text('تفعيل الموقع'), findsOneWidget);
    expect(find.byIcon(Icons.location_off_rounded), findsOneWidget);

    await dispose(tester);
  });

  testWidgets('خدمة الموقع مقفولة → رسالة التفعيل', (tester) async {
    await tester.pumpWidget(
      host(
        lastSentAt: ValueNotifier<DateTime?>(null),
        blocked: ValueNotifier(true),
        sharing: ValueNotifier(true),
      ),
    );

    expect(
      find.text('خدمة الموقع متوقفة — لن تتمكّن من إتمام الطلب قبل تفعيلها.'),
      findsOneWidget,
    );

    await dispose(tester);
  });

  testWidgets('آخر إرسال منذ 10 دقائق → رسالة قديمة بعدد الدقائق',
      (tester) async {
    await tester.pumpWidget(
      host(
        lastSentAt: ValueNotifier<DateTime?>(
          DateTime.now().subtract(const Duration(minutes: 10)),
        ),
        blocked: ValueNotifier(false),
        sharing: ValueNotifier(true),
      ),
    );

    expect(
      find.text(
        'آخر تحديث لموقعك منذ 10 دقيقة — لن تتمكّن من إتمام الطلب قبل تحديثه.',
      ),
      findsOneWidget,
    );

    await dispose(tester);
  });

  testWidgets('إرسال حديث (دقيقة واحدة) → لا يُرسم شيء', (tester) async {
    await tester.pumpWidget(
      host(
        lastSentAt: ValueNotifier<DateTime?>(
          DateTime.now().subtract(const Duration(minutes: 1)),
        ),
        blocked: ValueNotifier(false),
        sharing: ValueNotifier(true),
      ),
    );

    expect(find.byIcon(Icons.location_off_rounded), findsNothing);
    expect(find.text('تفعيل الموقع'), findsNothing);

    await dispose(tester);
  });

  testWidgets('تتحدّث الحالة فور إشعار ValueNotifier (إرسال جديد)',
      (tester) async {
    final lastSentAt = ValueNotifier<DateTime?>(
      DateTime.now().subtract(const Duration(minutes: 10)),
    );
    await tester.pumpWidget(
      host(
        lastSentAt: lastSentAt,
        blocked: ValueNotifier(false),
        sharing: ValueNotifier(true),
      ),
    );

    expect(find.text('تفعيل الموقع'), findsOneWidget);

    lastSentAt.value = DateTime.now();
    await tester.pump();

    expect(find.text('تفعيل الموقع'), findsNothing);

    await dispose(tester);
  });
}

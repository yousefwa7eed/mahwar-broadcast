import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/owner_home/widgets/home_tour_overlay.dart';

void main() {
  const steps = [
    ('نجدة فورية', 'أول عنصر'),
    ('خدمات الطوارئ', 'ثاني عنصر'),
    ('خريطة المزوّدين', 'ثالث عنصر'),
  ];

  Future<List<GlobalKey>> pumpTour(
    WidgetTester tester,
    VoidCallback onFinished,
  ) async {
    final keys = List.generate(steps.length, (_) => GlobalKey());
    final tourSteps = [
      for (var i = 0; i < steps.length; i++)
        HomeTourStep(target: keys[i], title: steps[i].$1, body: steps[i].$2),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final key in keys)
                        Container(
                          key: key,
                          height: 90,
                          margin: const EdgeInsets.only(top: 40),
                          color: Colors.grey,
                        ),
                      const SizedBox(height: 400),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: HomeTourOverlay(steps: tourSteps, onFinished: onFinished),
              ),
            ],
          ),
        ),
      ),
    );
    return keys;
  }

  /// يترك التمرير ينتهي ثم يقيس العنصر ويرسم البطاقة.
  Future<void> settleStep(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('الجولة تعرض الخطوات بالترتيب وتنتهي بزر «تم»', (tester) async {
    var finished = 0;
    await pumpTour(tester, () => finished++);
    await settleStep(tester);

    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('نجدة فورية'), findsOneWidget);
    expect(find.text('أول عنصر'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await settleStep(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('خدمات الطوارئ'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await settleStep(tester);
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('تم'), findsOneWidget);

    await tester.tap(find.text('تم'));
    expect(finished, 1);
  });

  testWidgets('زر «تخطي» ينهي الجولة من أي خطوة', (tester) async {
    var finished = 0;
    await pumpTour(tester, () => finished++);
    await settleStep(tester);

    await tester.tap(find.text('تخطي'));
    expect(finished, 1);
  });
}

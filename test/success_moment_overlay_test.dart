import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/widgets/success_moment_overlay.dart';

void main() {
  testWidgets('shows the card, then removes itself and completes once', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            context = ctx;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    var completions = 0;
    final done = SuccessMomentOverlay.show(
      context,
      title: 'تم إنشاء الطلب',
      body: 'اختر المزوّد الأنسب لك',
      duration: const Duration(seconds: 2),
    ).then((_) => completions++);

    await tester.pump();
    expect(find.text('تم إنشاء الطلب'), findsOneWidget);

    // تبقى ظاهرة أثناء المدة.
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('تم إنشاء الطلب'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
    expect(find.text('تم إنشاء الطلب'), findsNothing);

    await done;
    expect(completions, 1);
  });

  testWidgets('respects a custom duration', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            context = ctx;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    );

    var completed = false;
    final done = SuccessMomentOverlay.show(
      context,
      title: 'خلصنا',
      duration: const Duration(milliseconds: 300),
    ).then((_) => completed = true);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await done;
    expect(completed, isTrue);
    expect(find.text('خلصنا'), findsNothing);
  });
}

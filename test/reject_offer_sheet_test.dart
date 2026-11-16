import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/features/request_tracking/widgets/reject_offer_sheet.dart';

void main() {
  /// يفتح الورقة ويعيد مستقبل نتيجتها حتى يمكن فحص ما تعيده عند الإغلاق.
  Future<Future<RejectOfferSelection?>> open(WidgetTester tester) async {
    late Future<RejectOfferSelection?> result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  result = showRejectOfferSheet(
                    context,
                    title: 'رفض عرض السعر؟',
                    body: 'سيتم رفض العرض.',
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('«رفض بدون سبب» يغلق الورقة بقرار بلا سبب', (tester) async {
    final result = await open(tester);

    await tester.tap(find.text('رفض بدون سبب'));
    await tester.pumpAndSettle();

    final selection = await result;
    expect(selection, isNotNull);
    expect(selection!.hasReason, isFalse);
    expect(find.text('رفض بدون سبب'), findsNothing);
  });

  testWidgets('زر التأكيد معطّل قبل اختيار سبب ثم يتفعّل', (tester) async {
    await open(tester);

    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'تأكيد الرفض'),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('السعر غالي'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<ElevatedButton>(
            find.widgetWithText(ElevatedButton, 'تأكيد الرفض'),
          )
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('«سبب آخر» يفتح حقل الملاحظة ويُعاد نصّه مع السبب', (tester) async {
    final result = await open(tester);

    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('سبب آخر'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  محتاج أفضّل السعر  ');
    await tester.tap(find.text('تأكيد الرفض'));
    await tester.pumpAndSettle();

    final selection = await result;
    expect(selection!.reasonCode, 'other');
    expect(selection.note, 'محتاج أفضّل السعر');
  });
}

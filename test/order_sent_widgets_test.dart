import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/order.dart';
import 'package:mahwar/features/request_tracking/widgets/order_status_indicator.dart';
import 'package:mahwar/features/request_tracking/widgets/selected_provider_card.dart';

void main() {
  group('OrderStatusIndicator — طلب مُرسل لمزوّد', () {
    testWidgets('يعرض الإرسال وانتظار الرد لا «جاري البحث»', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OrderStatusIndicator(
              status: OrderStatus.pending,
              sentToProvider: true,
            ),
          ),
        ),
      );

      expect(find.text('تم إرسال طلبك للمزوّد'), findsOneWidget);
      expect(
        find.text('يراجع المزوّد طلبك ويرد بعرض سعر — سيصلك إشعار فور الرد.'),
        findsOneWidget,
      );
      expect(find.text('جاري البحث عن مزود...'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('pending بلا مزوّد يحتفظ بحالة البحث والمؤشر', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OrderStatusIndicator(status: OrderStatus.pending),
          ),
        ),
      );

      expect(find.text('جاري البحث عن مزود...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('SelectedProviderCard — المزوّد المختار', () {
    testWidgets('يعرض الورشة والاسم والحالة وزر الاتصال', (tester) async {
      var called = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SelectedProviderCard(
              providerName: 'أحمد محمود',
              workshopName: 'ورشة أحمد',
              isOnline: true,
              onCall: () => called = true,
            ),
          ),
        ),
      );

      expect(find.text('المزوّد المختار'), findsOneWidget);
      expect(find.text('ورشة أحمد'), findsOneWidget);
      expect(find.text('أحمد محمود'), findsOneWidget);
      expect(find.text('متاح الآن'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.call_rounded));
      expect(called, isTrue);
    });

    testWidgets('بلا اتصال: يوضّح أن المزوّد غير متاح', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SelectedProviderCard(
              providerName: 'ورشة أحمد',
              isOnline: false,
            ),
          ),
        ),
      );

      expect(find.text('غير متاح حالياً'), findsOneWidget);
      expect(find.byIcon(Icons.call_rounded), findsNothing);
    });
  });
}

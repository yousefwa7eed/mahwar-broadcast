import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/widgets/ringing_bell_icon.dart';

Widget wrap(int unread) => MaterialApp(
  home: Scaffold(
    body: Center(child: RingingBellIcon(unreadCount: unread)),
  ),
);

Transform bell(WidgetTester tester) => tester.widget<Transform>(
  find.descendant(
    of: find.byType(RingingBellIcon),
    matching: find.byType(Transform),
  ),
);

Future<void> disposeTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
}

void main() {
  testWidgets('يعرض جرساً ممتلئاً ويسكن بلا إشعارات غير مقروءة', (tester) async {
    await tester.pumpWidget(wrap(0));

    expect(find.byIcon(Icons.notifications_rounded), findsOneWidget);
    expect(bell(tester).transform.isIdentity(), isTrue);

    await disposeTree(tester);
  });

  testWidgets('يرن فور ارتفاع عدد غير المقروء ثم يعود للسكون', (tester) async {
    await tester.pumpWidget(wrap(0));
    await tester.pumpWidget(wrap(1));

    await tester.pump(const Duration(milliseconds: 100));
    expect(bell(tester).transform.isIdentity(), isFalse);

    await tester.pumpAndSettle();
    expect(bell(tester).transform.isIdentity(), isTrue);

    await disposeTree(tester);
  });

  testWidgets('يكرر الرنة كل بضع ثوانٍ طالما بقي غير مقروء', (tester) async {
    await tester.pumpWidget(wrap(2));
    await tester.pumpAndSettle();

    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 100));
    expect(bell(tester).transform.isIdentity(), isFalse);

    await disposeTree(tester);
  });

  testWidgets('يتوقف عن الرنة عند مسح غير المقروء', (tester) async {
    await tester.pumpWidget(wrap(3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();

    await tester.pumpWidget(wrap(0));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));

    expect(bell(tester).transform.isIdentity(), isTrue);

    await disposeTree(tester);
  });
}

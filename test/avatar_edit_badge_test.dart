import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/widgets/avatar_edit_badge.dart';

Widget _badge(double size) {
  return AvatarEditBadge(
    size: size,
    borderRadius: size * 0.28,
    onTap: () {},
    child: SizedBox(width: size, height: size),
  );
}

void main() {
  testWidgets('شريط القلم يختفي أثناء الانتقال ويظهر بعد استقرار المسار',
      (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Center(child: _HomeBadge())),
      ),
    );

    await tester.pump();
    await tester.pump();

    double targetOpacityOf(Finder badge) => tester
        .widget<AnimatedOpacity>(
          find.descendant(of: badge, matching: find.byType(AnimatedOpacity)),
        )
        .opacity;

    final badges = find.byType(AvatarEditBadge);
    expect(badges.evaluate().length, 1);
    expect(targetOpacityOf(badges), 1);

    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Center(child: _HomeBadge())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // أثناء الانتقال: المصدر أُخفي والهدف لا يسبق الصورة.
    expect(badges.evaluate().length, 2);
    expect(targetOpacityOf(badges.first), 0);
    expect(targetOpacityOf(badges.last), 0);

    // بعد اكتمال الانتقال (وصول الصورة) يظهر شريط الهدف بانزلاق وتلاشٍ.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(targetOpacityOf(badges.last), 1);

    // الرجوع: شريط المصدر يعود للظهور بعد استقرار مساره.
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(targetOpacityOf(find.byType(AvatarEditBadge)), 1);
  });
}

class _HomeBadge extends StatelessWidget {
  const _HomeBadge();

  @override
  Widget build(BuildContext context) => _badge(92);
}
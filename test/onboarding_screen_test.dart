import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/auth/onboarding_seen_store.dart';
import 'package:mahwar/features/splash_onboarding/onboarding_screen.dart';
import 'package:mahwar/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Widget buildScreen({VoidCallback? onFinished}) => MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: OnboardingScreen(onFinished: onFinished),
      );

  testWidgets('التمرير الكامل عبر الصفحات الثلاث يحفظ العلامة مرة واحدة',
      (tester) async {
    var finished = 0;
    await tester.pumpWidget(buildScreen(onFinished: () => finished++));

    expect(find.text('أسرع نجدة لطوارئ السيارات'), findsOneWidget);
    expect(await OnboardingSeenStore.instance.hasSeen(), isFalse);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('تسعير شفاف وبدون تعقيد'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('خدمة شاملة لكافة الأعطال'), findsOneWidget);
    expect(find.text('يلا نبدأ'), findsOneWidget);
    expect(find.text('التالي'), findsNothing);

    await tester.tap(find.text('يلا نبدأ'));
    await tester.pumpAndSettle();

    expect(finished, 1);
    expect(await OnboardingSeenStore.instance.hasSeen(), isTrue);
  });

  testWidgets('التخطي من أول صفحة يحفظ العلامة', (tester) async {
    var finished = 0;
    await tester.pumpWidget(buildScreen(onFinished: () => finished++));

    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();

    expect(finished, 1);
    expect(await OnboardingSeenStore.instance.hasSeen(), isTrue);
  });
}

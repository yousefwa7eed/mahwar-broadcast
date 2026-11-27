import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/widgets/spinning_verified_mark.dart';
import 'package:mahwar/features/provider_home/widgets/membership_card.dart';
import 'package:mahwar/features/provider_home/widgets/membership_dialog.dart';
import 'package:mahwar/l10n/app_localizations.dart';

void main() {
  testWidgets('بطاقة العضوية في الإعدادات: علامة ثابتة ووصف العضوية', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: MembershipCard(isDark: false, onTap: () {}),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('عضوية محور'), findsOneWidget);
    expect(find.text('مؤسس'), findsOneWidget);
    expect(
      find.text('ظهورك وتفاعلك مجانًا في مرحلة التأسيس'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('بطاقة العضوية: احتفال عند الفتح + نسخة ثقة بلا توسل', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showMembershipDialog(context),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('إنت من أول مزوّدين محور'), findsOneWidget);
    expect(
      find.textContaining('كل حاجة في محور مجانية دلوقتي'),
      findsOneWidget,
    );
    expect(
      find.textContaining('نداء النجدة وسحب الطوارئ مجاني للأبد'),
      findsOneWidget,
    );
    expect(find.text('تفاصيل نظام الاشتراك'), findsOneWidget);

    await tester.tap(find.text('حسناً'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('إنت من أول مزوّدين محور'), findsNothing);

    // نترك الاحتفال يكتمل حتى لا تبقى إطارات معلّقة.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('حوار العضوية: الختم يثبت نصف ثانية ثم يصغر بجوار اسم الورشة', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () =>
                    showMembershipDialog(context, workshopName: 'ورشة النور'),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final mark = find.byType(SpinningVerifiedMark);
    expect(tester.getSize(mark).width, 56);

    await tester.pump(const Duration(milliseconds: 1100));

    expect(tester.getSize(mark).width, closeTo(22, 0.5));
    expect(find.text('ورشة النور'), findsOneWidget);

    // نترك الاحتفال يكتمل حتى لا تبقى إطارات معلّقة.
    await tester.pump(const Duration(seconds: 3));
  });
}

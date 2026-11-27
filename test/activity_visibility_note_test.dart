import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/features/provider_home/widgets/activity_visibility_note.dart';
import 'package:mahwar/l10n/app_localizations.dart';

void main() {
  testWidgets('سطر حالة النشاط يتبع الزر ويختفي بعد 5 ثوان', (tester) async {
    final online = ValueNotifier<bool>(false);
    addTearDown(online.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: ListenableBuilder(
            listenable: online,
            builder: (_, _) => ActivityVisibilityNote(isOnline: online.value),
          ),
        ),
      ),
    );

    // يظهر في أول إطار ثم يكتمل انتقال الظهور.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('جاهز، لكن غير متاح'), findsOneWidget);

    // بعد 5 ثوان يختفي وحده.
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('جاهز، لكن غير متاح'), findsNothing);

    // تفعيل الحالة يظهر النص المختار ويبدأ عدّاد جديد.
    online.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('ظاهر للعملاء'), findsOneWidget);
    expect(find.text('جاهز، لكن غير متاح'), findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('ظاهر للعملاء'), findsNothing);
  });
}

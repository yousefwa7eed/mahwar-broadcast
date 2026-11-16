// حارس RTL لصفحات السياسات: كان `titlePadding` يستخدم `left: 56` الثابت، فيظهر
// العنوان ملتصقاً بزر الرجوع في العربية ومنزاحاً في الإنجليزية. الاختبار يثبت
// أن الحشوة اتجاهية وأن الصفحات الثلاث لا تفيض في اللغتين على شاشة ضيقة.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/settings/app_settings_cubit.dart';
import 'package:mahwar/features/legal/screens.dart';
import 'package:mahwar/l10n/app_localizations.dart';

Future<void> _loadAppFonts() async {
  const families = {
    'Cairo': [
      'assets/fonts/Cairo/Cairo-Regular.ttf',
      'assets/fonts/Cairo/Cairo-SemiBold.ttf',
      'assets/fonts/Cairo/Cairo-Bold.ttf',
    ],
    'Poppins': [
      'assets/fonts/Poppins/Poppins-Regular.ttf',
      'assets/fonts/Poppins/Poppins-Medium.ttf',
      'assets/fonts/Poppins/Poppins-Bold.ttf',
    ],
    'Zain': [
      'assets/fonts/Zain/Zain-Regular.ttf',
      'assets/fonts/Zain/Zain-Bold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final asset in entry.value) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}

Future<List<String>> _pumpLegal(
  WidgetTester tester,
  Widget screen, {
  required Locale locale,
}) async {
  tester.view.physicalSize = const Size(254, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final details = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = details.add;
  try {
    await tester.pumpWidget(
      BlocProvider<AppSettingsCubit>(
        create: (_) => AppSettingsCubit(),
        child: MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: app!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  } finally {
    FlutterError.onError = previousOnError;
  }
  final exception = tester.takeException();
  if (exception != null) {
    details.add(FlutterErrorDetails(exception: exception));
  }
  return details
      .map((d) => d.exception.toString())
      .where((m) => m.contains('overflowed') || m.contains('OVERFLOW'))
      .toList();
}

void main() {
  setUpAll(_loadAppFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('حشوة عنوان السياسات اتجاهية لا left/right ثابتين', (tester) async {
    await tester.pumpWidget(
      BlocProvider<AppSettingsCubit>(
        create: (_) => AppSettingsCubit(),
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const TermsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bar = tester.widget<FlexibleSpaceBar>(
      find.byType(FlexibleSpaceBar).first,
    );
    final padding = bar.titlePadding;
    expect(padding, isA<EdgeInsetsDirectional>());
    final directional = padding! as EdgeInsetsDirectional;
    expect(directional.start, 56);
  });

  for (final locale in const [Locale('ar'), Locale('en')]) {
    for (final entry in <String, Widget>{
      'الشروط': const TermsScreen(),
      'الخصوصية': const PrivacyScreen(),
      'المعايير': const StandardsScreen(),
    }.entries) {
      testWidgets('${entry.key} لا تفيض — ${locale.languageCode}', (
        tester,
      ) async {
        final overflows = await _pumpLegal(
          tester,
          entry.value,
          locale: locale,
        );
        expect(overflows, isEmpty, reason: overflows.join('\n'));
      });
    }
  }
}

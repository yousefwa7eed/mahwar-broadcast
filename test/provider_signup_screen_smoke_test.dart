import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/auth/auth_cubit.dart';
import 'package:mahwar/core/settings/app_settings_cubit.dart';
import 'package:mahwar/features/auth/signup_provider_screen.dart';
import 'package:mahwar/l10n/app_localizations.dart';

import 'fakes/fake_auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('provider signup renders owner-style sections without overflow', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AppSettingsCubit>(create: (_) => AppSettingsCubit()),
          BlocProvider<AuthCubit>(
            create: (_) => AuthCubit(service: FakeAuthService()),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const SignupProviderScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('حساب مقدم خدمة جديد'), findsOneWidget);
    expect(find.text('تعديل البيانات الشخصية'), findsOneWidget);
    expect(find.text('بيانات الورشة والخدمة'), findsOneWidget);
    expect(find.text('طريقة عملك'), findsOneWidget);
    expect(find.text('تغيير كلمة المرور'), findsOneWidget);
    // بقايا شاشة الدخول اختفت.
    expect(find.text('سجل دخول'), findsNothing);
    expect(find.text('مرحباً بعودتك، يرجى إدخال بيانات حسابك للمتابعة'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mahwar/core/auth/auth_cubit.dart' hide AuthState;
import 'package:mahwar/features/profile/change_password_screen.dart';
import 'package:mahwar/l10n/app_localizations.dart';

import 'fakes/fake_auth_service.dart';

/// «نسيت كلمة المرور؟» داخل نموذج تغيير كلمة المرور: يفتح مسار الاستعادة
/// القائم برقم الجلسة نفسه ودور المستخدم، فلا يُعاد إدخال الرقم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  (Widget, GoRouter) buildApp(FakeAuthService fake) {
    final router = GoRouter(
      initialLocation: '/change',
      routes: [
        GoRoute(
          path: '/change',
          builder: (context, state) => ChangePasswordScreen(service: fake),
        ),
        GoRoute(
          path: '/forgot-password',
          builder: (context, state) => Scaffold(
            body: Center(
              child: Text(
                'FORGOT|${state.uri.queryParameters['role']}|'
                '${state.uri.queryParameters['phone']}',
                key: const Key('forgot_placeholder'),
              ),
            ),
          ),
        ),
      ],
    );

    final app = BlocProvider<AuthCubit>(
      create: (_) => AuthCubit(service: fake),
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: ThemeData(useMaterial3: true),
      ),
    );
    return (app, router);
  }

  User user({String? phone}) => User(
    id: 'fake-user-id',
    appMetadata: const {},
    userMetadata: const {'role': 'provider'},
    aud: 'authenticated',
    createdAt: 'now',
    phone: phone,
  );

  testWidgets('الرابط يفتح الاستعادة بدور الجلسة ورقمها', (tester) async {
    final fake = FakeAuthService()
      ..user = user(phone: '201012345678')
      ..serverRole = 'provider';
    final (app, _) = buildApp(fake);

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.text('نسيت كلمة المرور؟'), findsOneWidget);
    await tester.tap(find.text('نسيت كلمة المرور؟'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('forgot_placeholder')), findsOneWidget);
    expect(find.text('FORGOT|provider|01012345678'), findsOneWidget);
  });

  testWidgets('جلسة بلا رقم: يفتح الاستعادة بلا تمرير رقم', (tester) async {
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'provider';
    final (app, _) = buildApp(fake);

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.text('نسيت كلمة المرور؟'));
    await tester.pumpAndSettle();

    expect(find.text('FORGOT|provider|null'), findsOneWidget);
  });
}

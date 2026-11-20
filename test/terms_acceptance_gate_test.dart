import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mahwar/core/auth/auth_cubit.dart' hide AuthState;
import 'package:mahwar/core/auth/terms_acceptance_store.dart';
import 'package:mahwar/core/router/app_router.dart';
import 'package:mahwar/core/services/location_gate_service.dart';
import 'package:mahwar/l10n/app_localizations.dart';

import 'fakes/fake_auth_service.dart';

/// بوابة إقرار قواعد الاستخدام: أول دخول لكل حساب على هذا الجهاز يمرّ
/// بشاشة الإقرار، ومن أقرّ سابقًا يمرّ مباشرة. وحلقة التحويل بين شاشات
/// البوابات (الشروط ⇄ الموقع) محجوبة: كل بوابة تستثني شاشات بقية البوابات.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocationGateService.instance.debugSetStatus(LocationGateStatus.unknown);
  });

  // بلا رقم هاتف: بوابة النسخة لا تتدخّل، فنعزل بوابة الإقرار وحدها.
  User user() => User(
    id: 'fake-user-id',
    appMetadata: const {},
    userMetadata: const {'role': 'car_owner'},
    aud: 'authenticated',
    createdAt: 'now',
  );

  (Widget, GoRouter) buildApp(FakeAuthService service, String initial) {
    final router = GoRouter(
      initialLocation: initial,
      redirect: appRedirect,
      routes: [
        GoRoute(
          path: '/home/owner',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('OWNER_HOME', key: Key('owner_home'))),
          ),
        ),
        GoRoute(
          path: '/terms-acceptance',
          builder: (context, state) => const Scaffold(
            body: Center(
              child: Text('TERMS_ACCEPTANCE', key: Key('terms_acceptance')),
            ),
          ),
        ),
        GoRoute(
          path: '/privacy',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('PRIVACY', key: Key('privacy'))),
          ),
        ),
        GoRoute(
          path: '/select-user-type',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('SELECT', key: Key('select'))),
          ),
        ),
        GoRoute(
          path: '/location-required',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('LOCATION', key: Key('location'))),
          ),
        ),
      ],
    );

    final app = BlocProvider<AuthCubit>(
      create: (_) => AuthCubit(service: service),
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

  String currentPath(GoRouter router) {
    final matches = router.routerDelegate.currentConfiguration.matches;
    return matches.isEmpty
        ? router.routerDelegate.currentConfiguration.uri.path
        : matches.last.matchedLocation;
  }

  testWidgets('حساب لم يقرّ يُوجَّه لشاشة الإقرار', (tester) async {
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/home/owner');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/terms-acceptance');
    expect(find.byKey(const Key('terms_acceptance')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('حساب أقرّ سابقًا يمرّ مباشرة', (tester) async {
    await TermsAcceptanceStore.instance.accept('fake-user-id');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/home/owner');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/home/owner');
    expect(find.byKey(const Key('owner_home')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('إقرار حساب آخر لا يعفي هذا الحساب', (tester) async {
    await TermsAcceptanceStore.instance.accept('someone-else');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/home/owner');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/terms-acceptance');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('صفحة الخصوصية مستثناة من البوابة', (tester) async {
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/privacy');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/privacy');

    await tester.pumpWidget(const SizedBox());
  });

  // الحادثة الواقعية: شروط غير مقرّة + خدمة موقع مطفأة معًا كانتا تدوران
  // /terms-acceptance ⇄ /location-required حتى يسقط go_router بـ
  // `redirect loop detected` على شاشة الخطأ الحمراء.
  testWidgets('شاشة الإقرار لا تُطرد إلى بوابة الموقع المحجوبة', (tester) async {
    LocationGateService.instance.debugSetStatus(
      LocationGateStatus.serviceOff,
    );
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/terms-acceptance');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/terms-acceptance');
    expect(find.byKey(const Key('terms_acceptance')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('شاشة بوابة الموقع لا تُطرد إلى بوابة الإقرار', (tester) async {
    LocationGateService.instance.debugSetStatus(
      LocationGateStatus.permissionDenied,
    );
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/location-required');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/location-required');
    expect(find.byKey(const Key('location')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('الحساب الذي أقرّ يُحبَس عند بوابة الموقع المحجوبة', (
    tester,
  ) async {
    await TermsAcceptanceStore.instance.accept('fake-user-id');
    LocationGateService.instance.debugSetStatus(
      LocationGateStatus.permissionDeniedForever,
    );
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/home/owner');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/location-required');
    expect(find.byKey(const Key('location')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    LocationGateService.instance.debugSetStatus(LocationGateStatus.unknown);
  });
}

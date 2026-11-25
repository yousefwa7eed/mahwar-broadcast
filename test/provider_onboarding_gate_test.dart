import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mahwar/core/auth/auth_cubit.dart' hide AuthState;
import 'package:mahwar/core/auth/provider_onboarding_store.dart';
import 'package:mahwar/core/auth/terms_acceptance_store.dart';
import 'package:mahwar/core/router/app_router.dart';
import 'package:mahwar/core/services/location_gate_service.dart';
import 'package:mahwar/l10n/app_localizations.dart';

import 'fakes/fake_auth_service.dart';

/// بوابة الإعداد الأولي للمزوّد: من يحمل علامة `pending` محليًا يُحوَّل من
/// `/home/provider` إلى صفحة الإعداد، ومن لا يحملها (المزوّدون الحاليون أو
/// بعد إتمام الإعداد) يمرّ مباشرة. وبوابة الإعداد مستثناة من بوابة الإقرار
/// فلا تحدث حلقة تحويل بين البوابتين.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocationGateService.instance.debugSetStatus(LocationGateStatus.unknown);
  });

  // بلا رقم هاتف: بوابتا النسخة والتوثيق لا تتدخّلان (phoneVerified = true)،
  // ونقبل الشروط مسبقًا لعزل بوابة الإعداد وحدها.
  User user() => User(
    id: 'fake-user-id',
    appMetadata: const {},
    userMetadata: const {'role': 'provider'},
    aud: 'authenticated',
    createdAt: 'now',
  );

  (Widget, GoRouter) buildApp(FakeAuthService service, String initial) {
    final router = GoRouter(
      initialLocation: initial,
      redirect: appRedirect,
      routes: [
        GoRoute(
          path: '/home/provider',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('PROVIDER_HOME', key: Key('provider_home'))),
          ),
        ),
        GoRoute(
          path: '/provider-onboarding',
          builder: (context, state) => const Scaffold(
            body: Center(
              child: Text('PROVIDER_ONBOARDING', key: Key('onboarding')),
            ),
          ),
        ),
        GoRoute(
          path: '/terms-acceptance',
          builder: (context, state) => const Scaffold(
            body: Center(child: Text('TERMS', key: Key('terms'))),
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

  testWidgets('مزوّد جديد بعلامة pending يُوجَّه لصفحة الإعداد', (tester) async {
    await TermsAcceptanceStore.instance.accept('fake-user-id');
    await ProviderOnboardingStore.instance.markPending('fake-user-id');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'provider';
    final (app, router) = buildApp(fake, '/home/provider');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/provider-onboarding');
    expect(find.byKey(const Key('onboarding')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('مزوّد بلا علامة pending يمرّ مباشرة للرئيسية', (tester) async {
    await TermsAcceptanceStore.instance.accept('fake-user-id');
    await ProviderOnboardingStore.instance.markPending('fake-user-id');
    await ProviderOnboardingStore.instance.markDone('fake-user-id');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'provider';
    final (app, router) = buildApp(fake, '/home/provider');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/home/provider');
    expect(find.byKey(const Key('provider_home')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('صفحة الإعداد مستثناة من بوابة الإقرار', (tester) async {
    await ProviderOnboardingStore.instance.markPending('fake-user-id');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'provider';
    final (app, router) = buildApp(fake, '/provider-onboarding');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(currentPath(router), '/provider-onboarding');
    expect(find.byKey(const Key('onboarding')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('علامة pending لا تُحوِّل حسابًا ليس مزوّدًا', (tester) async {
    await TermsAcceptanceStore.instance.accept('fake-user-id');
    await ProviderOnboardingStore.instance.markPending('fake-user-id');
    final fake = FakeAuthService()
      ..user = user()
      ..serverRole = 'car_owner';
    final (app, router) = buildApp(fake, '/home/provider');

    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    // حارس الدور يعيده لرئيسية دوره الفعلي، لا لصفحة إعداد المزوّد.
    expect(currentPath(router), isNot('/provider-onboarding'));

    await tester.pumpWidget(const SizedBox());
  });
}

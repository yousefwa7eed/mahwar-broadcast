import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:mahwar/core/router/app_router.dart';
import 'package:mahwar/core/theme/app_theme.dart';

void main() {
  test('مسارات العميل كلها تستخدم انتقال الصفحة الموحّد صراحةً', () {
    const ownerPaths = <String>[
      '/home/owner',
      '/request/create',
      '/request/track',
      '/request/providers',
      '/request/providers-map',
      '/request/provider-details',
      '/sos',
      '/orders/owner',
      '/notifications',
      '/notification/detail',
      '/profile',
      '/profile/edit',
      '/profile/cars',
      '/profile/change-password',
      '/profile/avatar',
      '/provider/profile',
      '/terms',
      '/privacy',
    ];

    final routes = <String, GoRoute>{
      for (final route in appRouter.configuration.routes.whereType<GoRoute>())
        route.path: route,
    };

    for (final path in ownerPaths) {
      final route = routes[path];
      expect(route, isNotNull, reason: 'مسار ناقص: $path');
      expect(route!.pageBuilder, isNotNull, reason: 'بلا انتقال: $path');
    }
  });

  test('أندرويد يستخدم الانتقال الناعم و iOS يبقى على كوبيرتينو', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final builders = theme.pageTransitionsTheme.builders;
      expect(
        builders[TargetPlatform.android],
        isA<SmoothPageTransitionsBuilder>(),
      );
      expect(
        builders[TargetPlatform.iOS],
        isA<CupertinoPageTransitionsBuilder>(),
      );
    }
    expect(
      const SmoothPageTransitionsBuilder().transitionDuration,
      kPageTransitionDuration,
    );
    expect(kPageTransitionDuration, const Duration(milliseconds: 420));
  });

  testWidgets('فتح صفحة جديدة يمر بانتقال متدرّج لا بظهور فوري', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorKey: navigatorKey,
        home: const Scaffold(body: Text('الصفحة الأولى')),
      ),
    );
    await tester.pumpAndSettle();

    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('الصفحة الثانية')),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    FadeTransition pageFade() => tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.text('الصفحة الثانية'),
            matching: find.byType(FadeTransition),
          )
          .first,
    );

    expect(pageFade().opacity.value, greaterThan(0.0));
    expect(pageFade().opacity.value, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(pageFade().opacity.value, 1.0);
  });
}

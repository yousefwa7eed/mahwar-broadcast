// حارس إعادة تصميم رئيسية العميل:
//  1. بطاقة الخريطة تكشف الموقع ثانيتين ثم تخفت وتظهر الدعوة للنقر
//  2. شبكة الخدمات في بطاقة واحدة بست خلايا (خمس خدمات + «قريباً»)
//  3. صورة العميل/المزوّد مربّعة ناعمة الحواف لا دائرية

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'package:mahwar/core/constants/avatar_config.dart';
import 'package:mahwar/features/owner_home/widgets/how_it_works_card.dart';
import 'package:mahwar/features/owner_home/widgets/nearby_map_card.dart';
import 'package:mahwar/features/owner_home/widgets/services_grid.dart';
import 'package:mahwar/features/owner_home/widgets/support_help_card.dart';

const LatLng _cairo = LatLng(30.0444, 31.2357);

/// طبقات البطاقة نفسها (التعتيم ثم الدعوة) — بلا سطر نسبة OpenStreetMap
/// الذي يضيفه OsmTileLayer داخل الخريطة نفسها.
List<AnimatedOpacity> _cardOverlays(WidgetTester tester) {
  final insideMap = tester
      .widgetList<AnimatedOpacity>(
        find.descendant(
          of: find.byType(FlutterMap),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .toSet();
  return tester
      .widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity))
      .where((layer) => !insideMap.contains(layer))
      .toList();
}

/// طبقة التعتيم المتدرّج من أسفل الخريطة (أول طبقة في البطاقة).
double _dimOpacity(WidgetTester tester) => _cardOverlays(tester).first.opacity;

double _hintOpacity(WidgetTester tester) => _cardOverlays(tester).last.opacity;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // flutter_map يخزّن بلاطات الخريطة عبر path_provider؛ نمنحه مجلداً مؤقتاً
  // في الاختبار بدل الـ MissingPluginException.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
  });

  testWidgets('الخريطة تكشف الموقع ثانيتين ثم تعتّم من الأسفل وتظهر الدعوة', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyMapCard(location: _cairo, onTap: () => tapped = true),
        ),
      ),
    );

    // أثناء الثانيتين الأوليين: الخريطة واضحة بلا تعتيم والدعوة مخفية.
    expect(_dimOpacity(tester), 0.0);
    expect(_hintOpacity(tester), 0.0);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // بعدها: تدرّج أسود من أسفل الفريم + نص الدعوة ظاهر.
    expect(_dimOpacity(tester), 1.0);
    expect(_hintOpacity(tester), 1.0);
    expect(find.text('انقر لرؤية الخدمات حواليك'), findsOneWidget);

    final gradientBox = tester.widget<DecoratedBox>(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).gradient is LinearGradient,
      ),
    );
    final gradient =
        (gradientBox.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(gradient.begin, Alignment.topCenter);
    expect(gradient.colors.last.a, greaterThan(0));

    await tester.tap(find.byType(NearbyMapCard));
    expect(tapped, isTrue);
  });

  testWidgets('دخول الرئيسية من جديد (تغيّر revealTick) يعيد كشف الموقع', (
    tester,
  ) async {
    Widget build(int tick) => MaterialApp(
      home: Scaffold(
        body: NearbyMapCard(location: _cairo, onTap: () {}, revealTick: tick),
      ),
    );

    await tester.pumpWidget(build(0));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(_dimOpacity(tester), 1.0);

    await tester.pumpWidget(build(1));
    expect(_dimOpacity(tester), 0.0);
    expect(_hintOpacity(tester), 0.0);

    // نُنهي الدورة حتى لا يبقى مؤقّت معلّقاً.
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('شبكة الخدمات: بطاقة واحدة بست خلايا تشمل مربع «قريباً»', (
    tester,
  ) async {
    final tapped = <ServiceCategory>[];
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: SingleChildScrollView(
              child: ServicesGrid(onServiceTap: tapped.add),
            ),
          ),
        ),
        GoRoute(
          path: '/more-services',
          builder: (context, state) => const Text('more-services-page'),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    expect(find.text('خدمات الطوارئ'), findsOneWidget);
    expect(find.text('قريباً المزيد من الخدمات'), findsOneWidget);
    expect(find.text('Fuel Delivery'), findsOneWidget);

    await tester.tap(find.text('Fuel Delivery'));
    expect(tapped.single.id, 'fuel');

    // مربع «قريباً» يفتح صفحة الخدمات القادمة ولا يضيف خدمة.
    await tester.tap(find.text('قريباً المزيد من الخدمات'));
    await tester.pumpAndSettle();
    expect(tapped, hasLength(1));
    expect(find.text('more-services-page'), findsOneWidget);
  });

  testWidgets('ذيل الرئيسية: خطوات «كيف تعمل محور؟» وصف الدعم', (tester) async {
    var supportTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const HowItWorksCard(),
                SupportHelpCard(onTap: () => supportTapped = true),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('كيف يعمل محور؟'), findsOneWidget);
    expect(find.text('اطلب خدمتك'), findsOneWidget);
    expect(find.text('استلم السعر ووافق'), findsOneWidget);
    expect(find.text('تابع وقيّم'), findsOneWidget);

    expect(find.text('محتاج مساعدة؟'), findsOneWidget);
    await tester.tap(find.text('محتاج مساعدة؟'));
    expect(supportTapped, isTrue);
  });

  testWidgets('صورة العميل مربّعة ناعمة الحواف لا دائرية', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AvatarWidget(role: 'car_owner', size: 48)),
      ),
    );

    expect(find.byType(CircleAvatar), findsNothing);

    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(AvatarWidget),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.shape, BoxShape.rectangle);
    expect(decoration.borderRadius, isNotNull);
  });
}

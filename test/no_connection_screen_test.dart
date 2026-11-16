// اختبارات شاشة «لا يوجد اتصال» وبوابتها: تظهر عند الانقطاع فقط، وزر
// «أعد المحاولة» يستدعي الفحص الطازج.

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mahwar/core/services/connectivity_service.dart';
import 'package:mahwar/core/widgets/no_connection_screen.dart';

Widget _wrap(Widget child) =>
    MaterialApp(home: child, debugShowCheckedModeBanner: false);

void main() {
  final service = ConnectivityService.instance;

  setUp(service.resetForTesting);
  tearDown(service.resetForTesting);

  group('NoConnectionScreen', () {
    testWidgets('يعرض العنوان والزر', (tester) async {
      await tester.pumpWidget(_wrap(const NoConnectionScreen()));

      expect(find.text('لا يوجد اتصال'), findsOneWidget);
      expect(find.text('أعد المحاولة'), findsOneWidget);
    });

    testWidgets('الضغط على الزر يستدعي onRetry مرة واحدة', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(NoConnectionScreen(onRetry: () => taps++)),
      );

      await tester.tap(find.text('أعد المحاولة'));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('أثناء إعادة المحاولة يظهر مؤشر ولا يعمل الزر', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _wrap(
          NoConnectionScreen(onRetry: () => taps++, isRetrying: true),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('أعد المحاولة'), findsNothing);

      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(taps, 0);
    });
  });

  group('ConnectionGate', () {
    testWidgets('يعرض المحتوى ثم شاشة الانقطاع عند فقد الشبكة', (tester) async {
      final interface = StreamController<List<ConnectivityResult>>();
      addTearDown(() => unawaited(interface.close()));

      service.probeOverride = () async => true;
      service.interfaceStreamOverride = () => interface.stream;

      await tester.pumpWidget(
        _wrap(const ConnectionGate(child: Text('محتوى التطبيق'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('محتوى التطبيق'), findsOneWidget);
      expect(find.text('لا يوجد اتصال'), findsNothing);

      interface.add([ConnectivityResult.none]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('لا يوجد اتصال'), findsOneWidget);
    });

    testWidgets('زر إعادة المحاولة يرفع الشاشة عند عودة الاتصال', (tester) async {
      final interface = StreamController<List<ConnectivityResult>>();
      addTearDown(() => unawaited(interface.close()));

      var online = false;
      service.probeOverride = () async => online;
      service.interfaceStreamOverride = () => interface.stream;

      await tester.pumpWidget(
        _wrap(const ConnectionGate(child: Text('محتوى التطبيق'))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('لا يوجد اتصال'), findsOneWidget);

      online = true;
      await tester.tap(find.text('أعد المحاولة'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('لا يوجد اتصال'), findsNothing);
    });
  });
}

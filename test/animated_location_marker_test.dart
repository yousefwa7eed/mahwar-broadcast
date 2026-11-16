import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:mahwar/core/widgets/animated_location_marker.dart';

Widget _map(LatLng point, {bool pulse = false}) {
  return MaterialApp(
    home: SizedBox(
      width: 400,
      height: 400,
      child: FlutterMap(
        options: MapOptions(initialCenter: point, initialZoom: 14),
        children: [
          AnimatedLocationMarkerLayer(
            point: point,
            size: 40,
            pulse: pulse,
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets('تعرض العلامة ثم تنزلق إلى الموقع الجديد بلا استثناءات', (
    tester,
  ) async {
    const first = LatLng(30.0444, 31.2357);
    const second = LatLng(30.0450, 31.2365);

    await tester.pumpWidget(_map(first));
    await tester.pump();
    expect(find.byIcon(Icons.location_pin), findsOneWidget);

    // موقع جديد: انتقال 700 مللي — نمرّره إطاراً بإطار بدل pumpAndSettle.
    await tester.pumpWidget(_map(second));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byIcon(Icons.location_pin), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('مع النبضة: الإطار يتقدّم بلا استثناءات', (tester) async {
    const point = LatLng(30.0444, 31.2357);
    await tester.pumpWidget(_map(point, pulse: true));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byIcon(Icons.location_pin), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

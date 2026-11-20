import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:mahwar/core/widgets/osm_tile_layer.dart';

/// خلفية الخريطة في الاختبار — كل بكسل يختلف عنها يعني بلاطة رُسمت فعلاً.
const Color _background = Color(0xFFE0E0E0);

/// صورة PNG بحجم 1×1 تُستخدم كبلاطة وهمية.
final Uint8List _tilePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

const String _primaryHost = 'tile.openstreetmap.org';
const String _fallbackHost = 'tile.openstreetmap.de';
const Set<String> _allHosts = {_primaryHost, _fallbackHost};

/// كاش قرص معلّق إلى الأبد — يحاكي فشل تهيئة مجلد الكاش في flutter_map المدمج.
class _HangingCache implements MapCachingProvider {
  @override
  bool get isSupported => true;

  @override
  Future<CachedMapTile?> getTile(String url) =>
      Completer<CachedMapTile?>().future;

  @override
  Future<void> putTile({
    required String url,
    required CachedMapTileMetadata metadata,
    Uint8List? bytes,
  }) async {}
}

/// شبكة وهمية: تُرجع بلاطة صالحة إلا للمضيفين المذكورين في [blockedHosts].
class _TileClient extends http.BaseClient {
  _TileClient({this.blockedHosts = const {}});

  final Set<String> blockedHosts;
  final List<String> requestedHosts = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestedHosts.add(request.url.host);
    if (blockedHosts.contains(request.url.host)) {
      throw http.ClientException('blocked: ${request.url}', request.url);
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return http.StreamedResponse(
      Stream<List<int>>.value(_tilePng),
      200,
      headers: const {'content-type': 'image/png'},
      request: request,
    );
  }
}

TileProvider _providerWith(_TileClient client, {MapCachingProvider? cache}) =>
    NetworkTileProvider(
      httpClient: client,
      // الافتراضي هو الكاش المدمج الذي يستدعي path_provider — غير متاح في
      // بيئة الاختبار ويعلّق البلاطات؛ نرضى بكاش معطّل صراحة.
      cachingProvider: cache ?? const DisabledMapCachingProvider(),
    );

Widget _mapUnderTest(Widget tileLayer) {
  return MaterialApp(
    home: RepaintBoundary(
      key: _boundaryKey,
      child: Container(
        color: _background,
        child: SizedBox(
          width: 400,
          height: 400,
          child: FlutterMap(
            options: const MapOptions(
              initialCenter: LatLng(30.0444, 31.2357),
              initialZoom: 15,
              interactionOptions: InteractionOptions(
                flags: InteractiveFlag.none,
              ),
            ),
            children: [tileLayer],
          ),
        ),
      ),
    ),
  );
}

final GlobalKey _boundaryKey = GlobalKey();

/// يمنح الشبكة والصور وقتاً حقيقياً للتقدّم، مع إطارات لإعادة الرسم.
Future<void> _settle(WidgetTester tester, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Future<int> _paintedPixels(WidgetTester tester) async {
  final boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  late ui.Image image;
  late ByteData? bytes;
  await tester.runAsync(() async {
    image = await boundary.toImage();
    bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  });
  final data = bytes!;
  var painted = 0;
  for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
    final r = data.getUint8(i);
    final g = data.getUint8(i + 1);
    final b = data.getUint8(i + 2);
    final a = data.getUint8(i + 3);
    if (a != 0 && (r != 0xE0 || g != 0xE0 || b != 0xE0)) painted++;
  }
  image.dispose();
  return painted;
}

void main() {
  setUp(() {
    GuardedMapCachingProvider.resetForTesting();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  testWidgets('كاش قرص معلّق لا يُجمّد الخريطة', (tester) async {
    final client = _TileClient();
    await tester.pumpWidget(
      _mapUnderTest(
        OsmTileLayer(
          tileProvider: _providerWith(
            client,
            cache: GuardedMapCachingProvider(delegate: _HangingCache()),
          ),
        ),
      ),
    );
    // أطول من kMapCacheDeadline حتى تنتهي مهلته وتُطلق البلاطات من الكاش.
    await _settle(tester, rounds: 16);

    expect(
      await _paintedPixels(tester),
      greaterThan(0),
      reason: 'بلاطات لم تُرسم — الكاش المعلّق جمّد الخريطة من جديد',
    );
  });

  testWidgets('المضيف الأساسي هو OpenStreetMap', (tester) async {
    final client = _TileClient();
    await tester.pumpWidget(
      _mapUnderTest(OsmTileLayer(tileProvider: _providerWith(client))),
    );
    await _settle(tester);

    expect(client.requestedHosts, isNotEmpty);
    expect(
      client.requestedHosts.every((host) => host == _primaryHost),
      isTrue,
      reason: 'طلبت بلاطات من مضيف غير OpenStreetMap قبل أي فشل',
    );
    expect(await _paintedPixels(tester), greaterThan(0));
  });

  testWidgets('حجب OpenStreetMap يبدّل تلقائياً للاحتياطي', (tester) async {
    final client = _TileClient(blockedHosts: {_primaryHost});
    await tester.pumpWidget(
      _mapUnderTest(OsmTileLayer(tileProvider: _providerWith(client))),
    );
    await _settle(tester);

    expect(client.requestedHosts, contains(_fallbackHost));
    expect(
      await _paintedPixels(tester),
      greaterThan(0),
      reason: 'المضيف الاحتياطي لم يرسم شيئاً',
    );
    expect(find.text('تعذّر تحميل الخريطة'), findsNothing);
  });

  testWidgets('فشل المضيفين معاً يُظهر رسالة وزر إعادة محاولة', (tester) async {
    final client = _TileClient(blockedHosts: _allHosts);
    await tester.pumpWidget(
      _mapUnderTest(OsmTileLayer(tileProvider: _providerWith(client))),
    );
    await _settle(tester);

    expect(find.text('تعذّر تحميل الخريطة'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    final before = client.requestedHosts.length;
    await tester.tap(find.text('إعادة المحاولة'));
    await _settle(tester);

    expect(client.requestedHosts.length, greaterThan(before));
    expect(find.text('تعذّر تحميل الخريطة'), findsOneWidget);
  });

  testWidgets('allowRetry: false يعرض الرسالة بلا زر', (tester) async {
    final client = _TileClient(blockedHosts: _allHosts);
    await tester.pumpWidget(
      _mapUnderTest(
        OsmTileLayer(allowRetry: false, tileProvider: _providerWith(client)),
      ),
    );
    await _settle(tester);

    expect(find.text('تعذّر تحميل الخريطة'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsNothing);
  });

  testWidgets('سطر النسبة يظهر عند فتح الخريطة ثم يخفت', (tester) async {
    final client = _TileClient();
    await tester.pumpWidget(
      _mapUnderTest(OsmTileLayer(tileProvider: _providerWith(client))),
    );
    await tester.pump();

    final attribution = find.text('© OpenStreetMap contributors');
    final fade = find.ancestor(
      of: attribution,
      matching: find.byType(AnimatedOpacity),
    );
    expect(attribution, findsOneWidget);
    expect(tester.widget<AnimatedOpacity>(fade).opacity, greaterThan(0));

    await tester.pump(kAttributionVisibleDuration);
    await tester.pump(const Duration(milliseconds: 800));

    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0);
  });
}

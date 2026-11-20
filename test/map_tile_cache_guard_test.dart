import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/widgets/osm_tile_layer.dart';

/// كاش يحاكي عطل مسار القرص: كل قراءة/كتابة تنتظر إلى الأبد.
class _HangingCache implements MapCachingProvider {
  final Completer<CachedMapTile?> _read = Completer<CachedMapTile?>();
  final Completer<void> _write = Completer<void>();

  @override
  bool get isSupported => true;

  @override
  Future<CachedMapTile?> getTile(String url) => _read.future;

  @override
  Future<void> putTile({
    required String url,
    required CachedMapTileMetadata metadata,
    Uint8List? bytes,
  }) =>
      _write.future;
}

/// كاش لا توفره المنصة إطلاقًا (path_provider غائب).
class _UnsupportedCache implements MapCachingProvider {
  @override
  bool get isSupported => throw StateError('no directory');

  @override
  Future<CachedMapTile?> getTile(String url) async =>
      throw StateError('no directory');

  @override
  Future<void> putTile({
    required String url,
    required CachedMapTileMetadata metadata,
    Uint8List? bytes,
  }) async =>
      throw StateError('no directory');
}

void main() {
  setUp(GuardedMapCachingProvider.resetForTesting);

  test('قراءة من كاش معلّق تنتهي بمهلة ولا تعلّق الخريطة', () async {
    final provider = GuardedMapCachingProvider(delegate: _HangingCache());

    final stopwatch = Stopwatch()..start();
    final tile = await provider.getTile('https://tile/1/2/3.png');
    stopwatch.stop();

    expect(tile, isNull);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 3)));
    // الفشل الأول يعطّل الكاش لبقية الجلسة بدل تكرار المهلة لكل بلاطة.
    expect(provider.isSupported, isFalse);
  });

  test('كاش غير مدعوم يعطّل نفسه بهدوء', () {
    final provider = GuardedMapCachingProvider(delegate: _UnsupportedCache());
    expect(provider.isSupported, isFalse);
  });

  test('فشل الكتابة لا يرمي', () async {
    final provider = GuardedMapCachingProvider(delegate: _HangingCache());

    await provider.putTile(
      url: 'https://tile/1/2/3.png',
      metadata: CachedMapTileMetadata(
        staleAt: DateTime.now().add(const Duration(days: 1)),
        lastModified: null,
        etag: null,
      ),
    );

    expect(provider.isSupported, isFalse);
  });
}

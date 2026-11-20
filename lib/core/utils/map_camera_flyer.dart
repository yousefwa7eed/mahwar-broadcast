import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// حركة كاميرا موحّدة لكل خرائط التطبيق: ابتعاد أولاً، ثم انزلاق ناعم إلى
/// الموقع، ثم اقتراب منه — بدل النقلة المفاجئة عبر `MapController.move`.
///
/// كل الحركة إطار بإطار على [MapController]، فتعمل بلا أي حزمة إضافية.
class MapCameraFlyer {
  MapCameraFlyer({
    required TickerProvider vsync,
    required this.controller,
    this.duration = const Duration(milliseconds: 1500),
  }) : _animation = AnimationController(vsync: vsync, duration: duration) {
    _animation.addListener(_apply);
  }

  final MapController controller;
  final Duration duration;
  final AnimationController _animation;

  /// نسب الزمن: خروج → انزلاق → دخول.
  static const double _outEnd = 0.28;
  static const double _panEnd = 0.74;

  /// مستويات الابتعاد قبل الانزلاق. مستوى واحد فقط: كل مستوى إضافي يطلب
  /// بلاطات على زووم وسيط لن تُستخدم — بيانات وبطء بلا فائدة بصرية.
  static const double _zoomOutLevels = 1;

  LatLng _startCenter = const LatLng(0, 0);
  LatLng _endCenter = const LatLng(0, 0);
  double _startZoom = 0;
  double _outZoom = 0;
  double _endZoom = 0;

  bool _disposed = false;

  bool get isAnimating => _animation.isAnimating;

  /// يطير إلى [target] بزووم [zoom]، أو إلى ما تُنتجه [fit] (تُحسب من كاميرا
  /// اللحظة نفسها لأنها تعتمد على مقاس الخريطة المعروض).
  Future<void> flyTo(LatLng target, {double? zoom, CameraFit? fit}) async {
    if (_disposed) return;

    final MapCamera camera;
    try {
      camera = controller.camera;
    } catch (_) {
      return; // الخريطة لم تُبنَ بعد.
    }

    var endCenter = target;
    var endZoom = zoom ?? camera.zoom;
    if (fit != null) {
      final fitted = fit.fit(camera);
      endCenter = fitted.center;
      endZoom = fitted.zoom;
    }

    final minZoom = camera.minZoom ?? 0;
    final maxZoom = camera.maxZoom ?? 25;

    _startCenter = camera.center;
    _startZoom = camera.zoom;
    _endCenter = endCenter;
    _endZoom = endZoom.clamp(minZoom, maxZoom).toDouble();
    _outZoom = (_startZoom < _endZoom ? _startZoom : _endZoom) - _zoomOutLevels;
    if (_outZoom < minZoom) _outZoom = minZoom;
    if (_outZoom > _startZoom) _outZoom = _startZoom;

    _animation.duration = duration;
    try {
      await _animation.forward(from: 0).orCancel;
    } on TickerCanceled {
      // أُلغيت بلمسة مستخدم أو بطلب طيران جديد.
    }
  }

  /// يوقف الحركة فوراً حيث وصلت — يُستدعى عند لمس المستخدم للخريطة حتى لا
  /// تتصارع إيماءته مع الكاميرا.
  void cancel() {
    if (_disposed) return;
    _animation.stop();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _animation.dispose();
  }

  void _apply() {
    if (_disposed) return;
    final t = _animation.value;

    final LatLng center;
    final double zoom;

    if (t <= _outEnd) {
      center = _startCenter;
      zoom = _lerp(
        _startZoom,
        _outZoom,
        Curves.easeOutCubic.transform(t / _outEnd),
      );
    } else if (t <= _panEnd) {
      final k = Curves.easeInOutCubic.transform(
        (t - _outEnd) / (_panEnd - _outEnd),
      );
      center = LatLng(
        _lerp(_startCenter.latitude, _endCenter.latitude, k),
        _lerp(_startCenter.longitude, _endCenter.longitude, k),
      );
      zoom = _outZoom;
    } else {
      center = _endCenter;
      zoom = _lerp(
        _outZoom,
        _endZoom,
        Curves.easeOutCubic.transform((t - _panEnd) / (1 - _panEnd)),
      );
    }

    try {
      controller.move(center, zoom);
    } catch (_) {
      // الخريطة فُصلت أو أُغلقت أثناء الحركة.
    }
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
}

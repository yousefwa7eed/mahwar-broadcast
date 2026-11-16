import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// طبقة علامة موقع حيّة تُستخدم بديلاً مباشراً عن [MarkerLayer] داخل
/// [FlutterMap]:
///
/// - تنزلق العلامة بسلاسة بين آخر موقعين (700 مللي) بدل القفز بين تحديثات
///   GPS كل 5 ثوانٍ.
/// - نبضة مقياس خفيفة (1.0 → 1.08 كل 1.6 ثانية) تقول «هذا موقعك الآن»
///   دون أن تسحب الانتباه عن الخريطة.
///
/// النبضة داخل العلامة وحدها، فلا يُعاد بناء [MarkerLayer] إلا أثناء حركة
/// الانتقال الفعلية.
class AnimatedLocationMarkerLayer extends StatefulWidget {
  final LatLng point;
  final Color color;
  final IconData icon;
  final double size;

  /// إيقاف النبضة (مثلاً لعلامة ثابتة لا تتحرك).
  final bool pulse;

  const AnimatedLocationMarkerLayer({
    super.key,
    required this.point,
    this.color = const Color(0xFFF57C00),
    this.icon = Icons.location_pin,
    this.size = 40,
    this.pulse = true,
  });

  @override
  State<AnimatedLocationMarkerLayer> createState() =>
      _AnimatedLocationMarkerLayerState();
}

class _AnimatedLocationMarkerLayerState extends State<AnimatedLocationMarkerLayer>
    with SingleTickerProviderStateMixin {
  static const Duration _moveDuration = Duration(milliseconds: 700);

  late final AnimationController _move;
  late LatLng _from;
  late LatLng _to;

  LatLng get _currentPoint {
    final t = Curves.easeOutCubic.transform(_move.value);
    return LatLng(
      ui.lerpDouble(_from.latitude, _to.latitude, t)!,
      ui.lerpDouble(_from.longitude, _to.longitude, t)!,
    );
  }

  @override
  void initState() {
    super.initState();
    _from = widget.point;
    _to = widget.point;
    _move = AnimationController(vsync: this, duration: _moveDuration)
      ..value = 1;
  }

  @override
  void didUpdateWidget(covariant AnimatedLocationMarkerLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.point != widget.point) {
      // نبدأ من حيث وصلت العلامة الآن (لا من الموقع المرسوم سابقاً) حتى لا
      // ترتد للخلف إن وصل تحديث جديد أثناء انتقال سابق.
      _from = _currentPoint;
      _to = widget.point;
      _move.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _move,
      builder: (context, _) => MarkerLayer(
        markers: [
          Marker(
            point: _currentPoint,
            width: widget.size,
            height: widget.size,
            child: _PulsingPin(
              color: widget.color,
              icon: widget.icon,
              size: widget.size,
              pulse: widget.pulse,
            ),
          ),
        ],
      ),
    );
  }
}

class _PulsingPin extends StatefulWidget {
  final Color color;
  final IconData icon;
  final double size;
  final bool pulse;

  const _PulsingPin({
    required this.color,
    required this.icon,
    required this.size,
    required this.pulse,
  });

  @override
  State<_PulsingPin> createState() => _PulsingPinState();
}

class _PulsingPinState extends State<_PulsingPin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.pulse) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulsingPin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pulse != widget.pulse) {
      if (widget.pulse) {
        _pulse.repeat(reverse: true);
      } else {
        _pulse
          ..stop()
          ..value = 0;
      }
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final icon = Icon(widget.icon, color: widget.color, size: widget.size);
    // احترام «تقليل الحركة» في إعدادات النظام: علامة ثابتة بلا نبضة.
    if (!widget.pulse || MediaQuery.disableAnimationsOf(context)) return icon;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Transform.scale(
        scale: 1 + 0.08 * Curves.easeInOut.transform(_pulse.value),
        child: child,
      ),
      child: icon,
    );
  }
}

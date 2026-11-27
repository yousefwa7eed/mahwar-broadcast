import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// احتفال قصير فوق الشاشة كلها — انفجار ورق ملوّن يتساقط ثم يختفي وحده.
///
/// يُستخدم عند فتح قسم العضوية. طبقة شفافة لا تلتقط اللمس، وتُحترم إعدادات
/// تقليل الحركة (لا شيء يُعرض إطلاقًا).
class ConfettiBurst {
  const ConfettiBurst._();

  static void show(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    late final OverlayEntry entry;
    var removed = false;
    void remove() {
      if (removed) return;
      removed = true;
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => _ConfettiLayer(onDone: remove),
    );
    overlay.insert(entry);
  }
}

class _ConfettiLayer extends StatefulWidget {
  final VoidCallback onDone;

  const _ConfettiLayer({required this.onDone});

  @override
  State<_ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<_ConfettiLayer>
    with SingleTickerProviderStateMixin {
  static const Duration _life = Duration(milliseconds: 2200);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _life,
  );
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(11);
    _particles = List.generate(90, (_) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.25;
      final speed = 380 + rnd.nextDouble() * 420;
      return _Particle(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        size: 4.5 + rnd.nextDouble() * 5.5,
        spin: (rnd.nextDouble() - 0.5) * 14,
        delay: rnd.nextDouble() * 0.18,
        color: _palette[rnd.nextInt(_palette.length)],
        round: rnd.nextBool(),
      );
    });
    _controller.forward().whenComplete(widget.onDone);
  }

  static const List<Color> _palette = [
    AppColors.verifiedBlue,
    Color(0xFF6FD3F5),
    AppColors.orangePrimary,
    AppColors.success,
    Color(0xFFFFD54F),
    Colors.white,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ConfettiPainter(_controller, _particles),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Particle {
  final double vx;
  final double vy;
  final double size;
  final double spin;
  final double delay;
  final Color color;
  final bool round;

  const _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.spin,
    required this.delay,
    required this.color,
    required this.round,
  });
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.progress, this.particles) : super(repaint: progress);

  final Animation<double> progress;
  final List<_Particle> particles;

  static const double _gravity = 1150;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value * 2.2;
    final origin = Offset(size.width / 2, size.height * 0.28);
    final fade = t < 1.75 ? 1.0 : ((2.2 - t) / 0.45).clamp(0.0, 1.0);

    for (final p in particles) {
      final life = t - p.delay;
      if (life <= 0) continue;
      final dx = p.vx * life;
      final dy = p.vy * life + 0.5 * _gravity * life * life;
      final center = origin + Offset(dx, dy);
      if (center.dy > size.height + 20) continue;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(p.spin * life);
      final paint = Paint()
        ..color = p.color.withValues(alpha: fade)
        ..isAntiAlias = true;
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 1.6,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => false;
}

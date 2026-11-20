import 'package:flutter/material.dart';

/// نقطة حالة نابضة: هالة تتّسع وتتلاشى حول نقطة ثابتة — تقول «حيّ الآن»
/// دون أن تسحب الانتباه. تُحترم إعدادات «تقليل الحركة» في النظام فتصبح نقطة
/// ساكنة بلا حركة.
class PulsingDot extends StatefulWidget {
  const PulsingDot({super.key, required this.color, this.size = 7});

  final Color color;
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.size * 2.2;
    final dot = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: widget.color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: widget.color.withValues(alpha: 0.55),
            blurRadius: 7,
          ),
        ],
      ),
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return SizedBox(width: box, height: box, child: Center(child: dot));
    }

    return SizedBox(
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) {
          final t = Curves.easeOut.transform(_pulse.value);
          final halo = widget.size * (1 + t * 1.2);
          return Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: (1 - t) * 0.4,
                child: Container(
                  width: halo,
                  height: halo,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: dot,
      ),
    );
  }
}

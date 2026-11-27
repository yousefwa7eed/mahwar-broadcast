import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// العلامة الزرقاء الأصلية بلا خلفية — الختم يدور حول نفسه ببطء بينما تبقى
/// علامة الصح ثابتة في وضعها، تُستخدم في قسم العضوية حيث المطلوب شكل احتفالي
/// لا شارة بجوار اسم.
class SpinningVerifiedMark extends StatefulWidget {
  final double size;
  final Color color;

  const SpinningVerifiedMark({
    super.key,
    this.size = 34,
    this.color = AppColors.verifiedBlue,
  });

  @override
  State<SpinningVerifiedMark> createState() => _SpinningVerifiedMarkState();
}

class _SpinningVerifiedMarkState extends State<SpinningVerifiedMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );
  bool? _reduceMotion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion == reduce) return;
    _reduceMotion = reduce;
    if (reduce) {
      _spin.stop();
    } else {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _spin,
        builder: (_, _) => SizedBox.square(
          dimension: widget.size,
          child: Stack(
            children: [
              Transform.rotate(
                angle: _spin.value * 2 * math.pi,
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _VerifiedSealPainter(widget.color),
                ),
              ),
              CustomPaint(
                size: Size.square(widget.size),
                painter: _VerifiedCheckPainter(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ختم التوثيق بنفس هندسة أيقونة `verified` الرسمية (12 رأسًا متناظرًا) —
/// شكلها هو الشكل المألوف لعلامة التوثيق، مرسومة بمسار متجهي حتى تبقى حادة
/// عند أي مقاس وعند الدوران.
class _VerifiedSealPainter extends CustomPainter {
  const _VerifiedSealPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);

    final seal = Path()
      ..moveTo(23, 12)
      ..lineTo(20.56, 9.21)
      ..lineTo(20.9, 5.52)
      ..lineTo(17.29, 4.7)
      ..lineTo(15.4, 1.5)
      ..lineTo(12, 2.96)
      ..lineTo(8.6, 1.5)
      ..lineTo(6.71, 4.69)
      ..lineTo(3.1, 5.5)
      ..lineTo(3.44, 9.2)
      ..lineTo(1, 12)
      ..lineTo(3.44, 14.79)
      ..lineTo(3.1, 18.49)
      ..lineTo(6.71, 19.31)
      ..lineTo(8.6, 22.5)
      ..lineTo(12, 21.03)
      ..lineTo(15.4, 22.49)
      ..lineTo(17.29, 19.3)
      ..lineTo(20.9, 18.48)
      ..lineTo(20.56, 14.79)
      ..close();
    canvas.drawPath(seal, Paint()..color = color..isAntiAlias = true);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VerifiedSealPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// علامة الصح البيضاء بنفس سماكة الأيقونة الرسمية — لا تدور مع الختم
/// فتبقى مقروءة دائمًا.
class _VerifiedCheckPainter extends CustomPainter {
  const _VerifiedCheckPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);

    final check = Path()
      ..moveTo(10.09, 16.72)
      ..lineTo(6.29, 12.91)
      ..lineTo(7.77, 11.43)
      ..lineTo(10.09, 13.76)
      ..lineTo(15.94, 7.89)
      ..lineTo(17.42, 9.37)
      ..close();
    canvas.drawPath(
      check,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VerifiedCheckPainter oldDelegate) => false;
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// رمادي أغمق، والفارق بين طرفَي التدرّج خفيف جداً فلا يبدو إلا كلمعة.
const List<Color> _bellGray = [Color(0xFF767C84), Color(0xFF6E747C)];

/// جرس إشعارات يرجّ حول نقطة تعليقه (أعلى الأيقونة) بدل أن يبقى ساكناً:
/// يرنّ فوراً عند وصول إشعار جديد (ارتفاع [unreadCount])، ثم يرنّ كل
/// [repeatEvery] طالما بقي هناك غير مقروء، ويسكت تماماً عند صفر.
class RingingBellIcon extends StatefulWidget {
  const RingingBellIcon({
    super.key,
    required this.unreadCount,
    this.icon = Icons.notifications_rounded,
    this.size = 28,
    this.gradient = _bellGray,
    this.repeatEvery = const Duration(seconds: 6),
  });

  final int unreadCount;
  final IconData icon;
  final double size;

  /// لونا تدرّج الأيقونة (أعلى ← أسفل) بدل لون مسطّح أسود.
  final List<Color> gradient;
  final Duration repeatEvery;

  @override
  State<RingingBellIcon> createState() => _RingingBellIconState();
}

class _RingingBellIconState extends State<RingingBellIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  Timer? _repeatTimer;

  @override
  void initState() {
    super.initState();
    _scheduleRepeat();
  }

  @override
  void didUpdateWidget(RingingBellIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.unreadCount > oldWidget.unreadCount) _ring();
    if ((widget.unreadCount > 0) != (oldWidget.unreadCount > 0)) {
      _scheduleRepeat();
    }
  }

  void _scheduleRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
    if (widget.unreadCount <= 0) return;
    _repeatTimer = Timer.periodic(widget.repeatEvery, (_) => _ring());
  }

  void _ring() {
    if (!mounted) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    _controller.forward(from: 0);
  }

  /// تذبذب مخمّد حول الصفر: ثلاث رجات تضعف تدريجياً حتى السكون عند t = 1.
  static double _angleFor(double t) {
    const amplitude = 0.22; // ≈ 12.6°
    final damping = (1 - t) * (1 - t);
    return amplitude * math.sin(t * math.pi * 6) * damping;
  }

  @override
  void dispose() {
    _repeatTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.rotate(
        // نقطة التعليق أعلى من منتصف الأيقونة، فالحركة تبدو كجرس يتدلّى.
        angle: _angleFor(_controller.value),
        alignment: const Alignment(0, -0.9),
        child: child,
      ),
      child: ShaderMask(
        // اللون الأبيض هنا مجرد قالب: ShaderMask يستبدله بألوان التدرّج.
        shaderCallback: (bounds) => LinearGradient(
          colors: widget.gradient,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: Icon(widget.icon, size: widget.size, color: Colors.white),
      ),
    );
  }
}

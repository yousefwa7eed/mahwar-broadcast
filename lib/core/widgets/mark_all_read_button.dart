import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// زر «تمييز الكل كمقروء» — نفس الزر في شاشة الإشعارات وتبويبها بالرئيسية
/// (العميل والمزوّد).
///
/// عند الظهور ([playHint]) ومع وجود إشعارات غير مقروءة فقط:
///  1. ينزلق نص التلميح من جانب الأيقونة، والأيقونة تهتزّ هزّة خفيفة كأنها
///     ريح (تستمر الهزّة أثناء خروج النص).
///  2. يبقى النص ٥ ثوانٍ ثم يعود وينكمش داخل الأيقونة.
///  3. لحظة اكتمال العودة تهتزّ الأيقونة ثانيةً وتتحوّل بتلاشٍ ناعم إلى
///     أيقونة بريد عليها علامة صح — معاينة لما يفعله الزر.
class MarkAllReadButton extends StatefulWidget {
  const MarkAllReadButton({
    super.key,
    required this.hasUnread,
    required this.onPressed,
    required this.label,
    required this.isDark,
    this.playHint = true,
  });

  final bool hasUnread;
  final VoidCallback onPressed;
  final String label;
  final bool isDark;

  /// يبدأ التلميح عند الظهور؛ التبويبات المخفية تُمرّر false حتى لا يُهدر
  /// التمهيد خارج الشاشة، ويُعاد عند دخول التبويب.
  final bool playHint;

  @override
  State<MarkAllReadButton> createState() => _MarkAllReadButtonState();
}

class _MarkAllReadButtonState extends State<MarkAllReadButton>
    with TickerProviderStateMixin {
  static const Duration _holdFor = Duration(seconds: 5);

  late final AnimationController _label = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 420),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  Timer? _holdTimer;
  bool _hintStarted = false;
  bool _showReadIcon = false;

  @override
  void initState() {
    super.initState();
    _showReadIcon = !widget.hasUnread;
  }

  @override
  void didUpdateWidget(covariant MarkAllReadButton oldWidget) {
    super.didUpdateWidget(oldWidget);

    // دخل التبويب من جديد → تلميح جديد من أوله.
    if (!oldWidget.playHint && widget.playHint) {
      _hintStarted = false;
      _showReadIcon = !widget.hasUnread;
    }

    // وصل غير مقروء جديد بعد أن صفّر المستخدم العدّاد → نعود لأيقونة «غير
    // مقروء» بلا إعادة عرض التلميح.
    if (!oldWidget.hasUnread && widget.hasUnread) _showReadIcon = false;

    // صفّر العدّاد من مسار آخر (فتح الإشعارات واحداً واحداً مثلاً) → نسحب
    // التلميح فوراً ونثبّت أيقونة القراءة.
    if (oldWidget.hasUnread && !widget.hasUnread) {
      _holdTimer?.cancel();
      _holdTimer = null;
      _label.reverse();
      _showReadIcon = true;
    }
  }

  void _startHint() {
    _holdTimer?.cancel();
    _label.forward(from: 0);
    _shake.forward(from: 0);
    _holdTimer = Timer(_holdFor, () async {
      if (!mounted) return;
      await _label.reverse();
      if (!mounted) return;
      _shake.forward(from: 0);
      setState(() => _showReadIcon = true);
    });
  }

  void _handlePress() {
    if (!widget.hasUnread) return;
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_label.value > 0) _label.reverse();
    _shake.forward(from: 0);
    if (!_showReadIcon) setState(() => _showReadIcon = true);
    widget.onPressed();
  }

  /// هزّة ريح مخمّدة: تتلاشى مع الوقت بدل أن تدور باستمرار.
  double get _shakeAngle {
    final t = _shake.value;
    if (t == 0 || t >= 1) return 0;
    return math.sin(t * math.pi * 5) * math.pow(1 - t, 1.6) * 0.11;
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _label.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.playHint && widget.hasUnread && !_hintStarted) {
      _hintStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.hasUnread) _startHint();
      });
    }

    final accent = widget.hasUnread
        ? AppColors.orangePrimary
        : (widget.isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.hasUnread ? _handlePress : null,
          child: AnimatedBuilder(
            animation: _label,
            builder: (context, child) => ClipRect(
              child: Align(
                // النص مثبّت عند الحافة المتحرّكة فتبدو الجملة منزلقة من خلف
                // الأيقونة (بدل كشف كامل النص دفعة واحدة).
                alignment: AlignmentDirectional.centerStart,
                widthFactor: _label.value,
                child: FadeTransition(opacity: _label, child: child),
              ),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: 6, end: 4),
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: widget.label,
          onPressed: widget.hasUnread ? _handlePress : null,
          icon: AnimatedBuilder(
            animation: _shake,
            builder: (context, child) => Transform.rotate(
              angle: _shakeAngle,
              alignment: Alignment.bottomCenter,
              child: child,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.78, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: Icon(
                _showReadIcon
                    ? Icons.mark_email_read_outlined
                    : Icons.mark_email_unread_outlined,
                key: ValueKey<bool>(_showReadIcon),
                color: accent,
                size: 26,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

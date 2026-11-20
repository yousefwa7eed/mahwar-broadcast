import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// زر «عرض الكل» بأسلوب قرص أسود ونص أبيض — يفصل الزر بصرياً عن النص
/// المجاور فيبدو قابلاً للنقر بدل أن يذوب في العنوان.
///
/// عند أول ظهور للتبويب ([playHint]) يبدأ تمهيد هادئ: تظهر عين تنظر
/// يميناً ويساراً ثم تختفي ويتحوّل مكانها إلى النص — إشارة واحدة إلى أن
/// هذا العنصر زر.
class ViewAllButton extends StatefulWidget {
  const ViewAllButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.playHint = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// يبدأ التمهيد عند الانتقال false → true (فتح تبويب الطلبات).
  final bool playHint;

  @override
  State<ViewAllButton> createState() => _ViewAllButtonState();
}

class _ViewAllButtonState extends State<ViewAllButton>
    with SingleTickerProviderStateMixin {
  // ٢٤٠٠ مللي: ظهور العين (~٢٠٠) + نظر يمين/يسار (~١.٢ ثانية) + تبادل
  // مع النص (~٢٥٠) + ثبات النص.
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    value: widget.playHint ? 0 : 1,
  );

  static const double _sweepPx = 3.5;

  @override
  void initState() {
    super.initState();
    if (widget.playHint) _scheduleForward();
  }

  @override
  void didUpdateWidget(covariant ViewAllButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.playHint && widget.playHint) {
      _scheduleForward(from: 0);
    }
  }

  void _scheduleForward({double from = 0}) {
    // بعد أول إطار: لا نبدأ الحركة قبل أن يصبح الزر على الشاشة.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reveal.forward(from: from);
    });
  }

  /// نصف قطر زاوية الكارت (GroupedCard.radius = 22) ناقص مسافة الزر عن حافة
  /// الكارت (8 في GroupedSectionHeader) — فيبدو القرص محفوراً داخل الكارت
  /// بزوايا متوازية معه، لا نصف قطر مستقل.
  static const Radius _pillRadius = Radius.circular(14);

  /// نظرة يمين/يسار مخمّدة داخل نافذة زمنية محددة.
  double get _eyeDx {
    final t = _reveal.value;
    const start = 0.12, end = 0.66;
    if (t <= start || t >= end) return 0;
    final local = (t - start) / (end - start);
    return math.sin(local * math.pi * 5) * math.sin(local * math.pi) * _sweepPx;
  }

  double get _eyeOpacity {
    final t = _reveal.value;
    if (t >= 0.68) return 0;
    if (t < 0.08) return Curves.easeOut.transform(t / 0.08);
    if (t > 0.6) return 1 - Curves.easeIn.transform((t - 0.6) / 0.08);
    return 1;
  }

  double get _eyeScale {
    final t = _reveal.value;
    if (t >= 0.08) return 1;
    return 0.6 + 0.4 * Curves.easeOutBack.transform(t / 0.08);
  }

  double get _textOpacity {
    final t = _reveal.value;
    if (t <= 0.6) return 0;
    if (t >= 0.72) return 1;
    return Curves.easeOut.transform((t - 0.6) / 0.12);
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _reveal,
      builder: (context, _) {
        final eye = _eyeOpacity;
        return Material(
          color: AppColors.darkBackground,
          borderRadius: const BorderRadius.all(_pillRadius),
          child: InkWell(
            borderRadius: const BorderRadius.all(_pillRadius),
            onTap: widget.onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              // النص هو الذي يحدد عرض القرص دائماً، فالعين فوقه لا تغيّر
              // حجم الزر بين الحالتين.
              child: SizedBox(
                height: 32,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: _textOpacity,
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (eye > 0)
                      Opacity(
                        opacity: eye,
                        child: Transform.translate(
                          offset: Offset(_eyeDx, 0),
                          child: Transform.scale(
                            scale: _eyeScale,
                            child: const Icon(
                              Icons.visibility_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

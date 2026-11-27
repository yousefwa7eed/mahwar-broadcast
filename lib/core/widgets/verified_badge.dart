import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';

/// علامة التوثيق الزرقاء بجانب اسم المزوّد.
///
/// الأنميشن «بوب + هالة» يشتغل مرة كل ما العلامة تُعرض (كل تركيب جديد للويدجت)،
/// ويتوقف تلقائياً لو المستخدم مقفّل أنميشن النظام أو الويدجت جوه تبويب مخفي
/// (TickerMode) — فيبدأ عند رؤيتها فعلاً.
class VerifiedBadge extends StatefulWidget {
  const VerifiedBadge({
    super.key,
    this.size = 16,
    this.color,
    this.animate = true,
  });

  final double size;

  /// افتراضياً أزرق العلامة المعروف؛ يُمرَّر لون آخر فقط فوق خلفية تحتاج تبايناً.
  final Color? color;

  final bool animate;

  @override
  State<VerifiedBadge> createState() => _VerifiedBadgeState();
}

class _VerifiedBadgeState extends State<VerifiedBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _pop = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.55, curve: Curves.easeOutBack),
  );
  late final Animation<double> _halo = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.06, 0.9, curve: Curves.easeOutCubic),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!widget.animate || reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = widget.color ?? AppColors.verifiedBlue;
    return Semantics(
      label: l10n?.verifiedBadgeLabel ?? 'مزوّد موثّق',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final scale = 0.4 + 0.6 * _pop.value;
            final halo = _halo.value;
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (halo > 0 && halo < 1)
                  Opacity(
                    opacity: (1 - halo) * 0.45,
                    child: Transform.scale(
                      scale: 1 + halo * 0.9,
                      child: Container(
                        width: widget.size,
                        height: widget.size,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                    ),
                  ),
                Transform.scale(
                  scale: scale.clamp(0.0, 1.25),
                  child: child,
                ),
              ],
            );
          },
          child: Icon(
            Icons.verified_rounded,
            size: widget.size,
            color: color,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/verified_badge.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة العضوية في إعدادات المزوّد: علامة توثيق ثابتة لا تدور (الحركة
/// محفوظة لرأس حوار العضوية وحده)، ولمعة تمر على البطاقة كل حين — الشكل
/// يوحي بعضوية قائمة لا بإعلان اشتراك قادم.
class MembershipCard extends StatefulWidget {
  final bool isDark;
  final VoidCallback onTap;

  const MembershipCard({super.key, required this.isDark, required this.onTap});

  @override
  State<MembershipCard> createState() => _MembershipCardState();
}

class _MembershipCardState extends State<MembershipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sheen = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 5200),
  );
  bool? _reduceMotion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion == reduce) return;
    _reduceMotion = reduce;
    if (reduce) {
      _sheen.stop();
    } else {
      _sheen.repeat();
    }
  }

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.verifiedBlue.withValues(alpha: isDark ? .38 : .30),
          ),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [
              AppColors.verifiedBlue.withValues(alpha: isDark ? .26 : .17),
              AppColors.verifiedBlue.withValues(alpha: isDark ? .07 : .04),
            ],
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: widget.onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AnimatedBuilder(
                      animation: _sheen,
                      builder: (_, _) => CustomPaint(
                        painter: _SheenPainter(_sheen, isDark: isDark),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 12, 14),
                child: Row(
                  children: [
                    const VerifiedBadge(size: 40, animate: false),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l10n?.membershipTitle ?? 'عضوية محور',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.verifiedBlue,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  l10n?.membershipFounderBadge ?? 'مؤسس',
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n?.membershipSubtitle ??
                                'ظهورك وتفاعلك مجانًا في مرحلة التأسيس',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              height: 1.4,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.progress, {required this.isDark})
    : super(repaint: progress);

  final Animation<double> progress;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeInOutCubic.transform(
      (progress.value / 0.34).clamp(0.0, 1.0),
    );
    if (t <= 0 || t >= 1) return;

    final bandWidth = size.width * 0.30;
    final travel = size.width * 1.7;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-0.55);
    final x = -travel / 2 + t * travel;
    final rect = Rect.fromLTWH(x - bandWidth / 2, -size.height, bandWidth, size.height * 2);
    final paint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: isDark ? 0.10 : 0.32),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SheenPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

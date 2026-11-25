import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// كارت شكر يظهر مرة واحدة في الرئيسية بعد إقرار طريقة العمل.
///
/// يفضل ظاهراً ٥ ثوانٍ كاملة بعدّاد مرئي، ثم يتلاشى بنعومة وينادي
/// [onFinished] حتى تُزيله الشاشة من شجرتها. لا يختفي قبل أن يُقرأ.
class WorkModeThanksBanner extends StatefulWidget {
  const WorkModeThanksBanner({
    super.key,
    required this.isDark,
    required this.onFinished,
  });

  final bool isDark;
  final VoidCallback onFinished;

  @override
  State<WorkModeThanksBanner> createState() => _WorkModeThanksBannerState();
}

class _WorkModeThanksBannerState extends State<WorkModeThanksBanner>
    with SingleTickerProviderStateMixin {
  static const Duration _visibleFor = Duration(seconds: 5);
  static const Duration _fadeFor = Duration(milliseconds: 550);

  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: _visibleFor,
  )..addStatusListener((status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _fading = true);
    }
  });

  bool _fading = false;

  @override
  void initState() {
    super.initState();
    _countdown.forward();
  }

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;

    return AnimatedOpacity(
      opacity: _fading ? 0 : 1,
      duration: _fadeFor,
      curve: Curves.easeInOut,
      onEnd: widget.onFinished,
      child: AnimatedSlide(
        offset: _fading ? const Offset(0, -0.06) : Offset.zero,
        duration: _fadeFor,
        curve: Curves.easeInOut,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 20,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n?.workModeThanksTitle ?? 'شكرًا لك',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n?.workModeThanksBody ??
                    'طريقة عملك اتسجلت، وظهورك للعملاء بقى مطابق لاختيارك.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.5,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 8),
              // العدّاد: شريط رفيع ينكمش لآخر جهة القراءة ثم يبدأ التلاشي.
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 3,
                  child: AnimatedBuilder(
                    animation: _countdown,
                    builder: (context, _) => Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FractionallySizedBox(
                        widthFactor: 1 - _countdown.value,
                        child: Container(
                          color: AppColors.success.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

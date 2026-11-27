import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/onboarding_seen_store.dart';
import '../../core/constants/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// مقدمة أول تشغيل: ثلاث صفحات عامة تظهر مرة واحدة قبل اختيار نوع الحساب.
/// بلا عدّاد تلقائي — كل صفحة تُقلب يدويًا (سحب أو زر)، والإكمال أو التخطي
/// يكتب علامة [OnboardingSeenStore] فلا تعود المقدمة على نفس التثبيت.
class OnboardingScreen extends StatefulWidget {
  /// بديل التوجيه عند الإكمال — تستخدمه الاختبارات بدل الراوتر الكامل.
  final VoidCallback? onFinished;

  const OnboardingScreen({super.key, this.onFinished});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pageCount = 3;

  final PageController _controller = PageController();
  int _index = 0;
  bool _finishing = false;

  bool get _isLast => _index == _pageCount - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    await OnboardingSeenStore.instance.markSeen();
    if (!mounted) return;
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
      return;
    }
    context.go('/select-user-type');
  }

  void _next() {
    if (_isLast) {
      _finish();
      return;
    }
    HapticFeedback.selectionClick();
    _controller.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  List<_IntroSlide> _slides(AppLocalizations? l10n) => [
    _IntroSlide(
      art: 'assets/onboarding/intro_request.png',
      title: l10n?.onboardingTitle1 ?? 'أسرع نجدة لطوارئ السيارات',
      description:
          l10n?.onboardingDesc1 ??
          'محور يربطك بأقرب أونياش وفنيي طوارئ الطرق جغرافياً في ثوانٍ معدودة.',
    ),
    _IntroSlide(
      art: 'assets/onboarding/intro_offers.png',
      title: l10n?.onboardingTitle2 ?? 'تسعير شفاف وبدون تعقيد',
      description:
          l10n?.onboardingDesc2 ??
          'استلم عرض السعر المباشر من مقدم الخدمة واقبل أو ارفض بضغطة زر.',
    ),
    _IntroSlide(
      art: 'assets/onboarding/intro_arrival.png',
      title: l10n?.onboardingTitle3 ?? 'خدمة شاملة لكافة الأعطال',
      description:
          l10n?.onboardingDesc3 ??
          'سواء احتجت ونش، أو تغير إطار، بنزين، بطارية، أو ميكانيكي طوارئ.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final bodyFont = isArabic ? 'Cairo' : 'Poppins';
    final titleFont = isArabic ? 'Zain' : 'Poppins';
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final background = isDark
        ? AppColors.darkBackground
        : AppColors.lightBackground;
    final primaryText = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final slides = _slides(l10n);

    return Scaffold(
      backgroundColor: background,
      body: Stack(
        children: [
          _Backdrop(isDark: isDark),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 8, 0),
                  child: Row(
                    children: [
                      _BrandMark(textColor: primaryText),
                      const Spacer(),
                      TextButton(
                        onPressed: _finish,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          foregroundColor: secondaryText,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          l10n?.skip ?? 'تخطي',
                          style: TextStyle(
                            fontFamily: bodyFont,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: slides.length,
                    onPageChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _index = index);
                    },
                    itemBuilder: (context, index) => _IntroSlideView(
                      slide: slides[index],
                      page: _controller,
                      index: index,
                      titleFont: titleFont,
                      bodyFont: bodyFont,
                      primaryText: primaryText,
                      secondaryText: secondaryText,
                      isDark: isDark,
                      reduceMotion: reduceMotion,
                    ),
                  ),
                ),
                _PageDots(
                  count: slides.length,
                  index: _index,
                  inactiveColor: secondaryText,
                  reduceMotion: reduceMotion,
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _PrimaryCta(
                    label: _isLast
                        ? (l10n?.onboardingStart ?? 'يلا نبدأ')
                        : (l10n?.next ?? 'التالي'),
                    fontFamily: bodyFont,
                    trailingIcon: _isLast
                        ? Icons.check_rounded
                        : (isRtl
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_forward_rounded),
                    onTap: _next,
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroSlide {
  const _IntroSlide({
    required this.art,
    required this.title,
    required this.description,
  });

  final String art;
  final String title;
  final String description;
}

class _IntroSlideView extends StatelessWidget {
  const _IntroSlideView({
    required this.slide,
    required this.page,
    required this.index,
    required this.titleFont,
    required this.bodyFont,
    required this.primaryText,
    required this.secondaryText,
    required this.isDark,
    required this.reduceMotion,
  });

  final _IntroSlide slide;
  final PageController page;
  final int index;
  final String titleFont;
  final String bodyFont;
  final Color primaryText;
  final Color secondaryText;
  final bool isDark;
  final bool reduceMotion;

  double get _delta {
    if (reduceMotion) return 0;
    double current = index.toDouble();
    if (page.hasClients && page.position.haveDimensions) {
      current = page.page ?? index.toDouble();
    }
    return (current - index).clamp(-1.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: page,
      builder: (context, _) {
        final delta = _delta;
        final visibility = (1 - delta.abs()).clamp(0.0, 1.0);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 24, 0),
                child: Transform.translate(
                  offset: Offset(delta * 46, 0),
                  child: Transform.scale(
                    scale: 1 - (delta.abs() * 0.06),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final side = math.min(
                          constraints.maxWidth,
                          constraints.maxHeight,
                        );
                        return Center(
                          child: Container(
                            width: side,
                            height: side,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F8FA),
                              borderRadius: BorderRadius.circular(side * 0.09),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.white,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: isDark
                                      ? Colors.black.withValues(alpha: 0.45)
                                      : AppColors.orangePrimary.withValues(
                                          alpha: 0.10,
                                        ),
                                  blurRadius: 34,
                                  spreadRadius: -6,
                                  offset: const Offset(0, 18),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(side * 0.09),
                              child: Image.asset(
                                slide.art,
                                fit: BoxFit.cover,
                                excludeFromSemantics: true,
                                frameBuilder: (context, child, frame, sync) {
                                  if (sync || reduceMotion) return child;
                                  return AnimatedOpacity(
                                    opacity: frame == null ? 0 : 1,
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOut,
                                    child: child,
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(28, 22, 28, 4),
              child: Opacity(
                opacity: 0.35 + (visibility * 0.65),
                child: Transform.translate(
                  offset: Offset(delta * 64, delta.abs() * 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '0${index + 1}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.4,
                          color: AppColors.orangePrimary.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        slide.title,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: titleFont,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                          height: 1.32,
                          letterSpacing: -0.2,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        slide.description,
                        textAlign: TextAlign.start,
                        style: TextStyle(
                          fontFamily: bodyFont,
                          fontSize: 15,
                          height: 1.65,
                          color: secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            top: -140,
            left: -80,
            right: -80,
            child: Container(
              height: 380,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.topCenter,
                  radius: 0.9,
                  colors: [
                    AppColors.orangePrimary.withValues(
                      alpha: isDark ? 0.16 : 0.12,
                    ),
                    AppColors.orangePrimary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: -120,
            bottom: -160,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    (isDark
                            ? AppColors.iconVioletTile.last
                            : const Color(0xFF2F80ED))
                        .withValues(alpha: isDark ? 0.10 : 0.05),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.textColor});

  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Image.asset(
            'assets/app_icon.png',
            width: 26,
            height: 26,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: AppColors.orangePrimary,
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Icon(
                Icons.hub_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'مِحْوَر',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.count,
    required this.index,
    required this.inactiveColor,
    required this.reduceMotion,
  });

  final int count;
  final int index;
  final Color inactiveColor;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final active = i == index;
        return AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsetsDirectional.only(end: 6),
          width: active ? 26 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active
                ? AppColors.orangePrimary
                : inactiveColor.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(4),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: AppColors.orangePrimary.withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
        );
      }),
    );
  }
}

class _PrimaryCta extends StatefulWidget {
  const _PrimaryCta({
    required this.label,
    required this.fontFamily,
    required this.trailingIcon,
    required this.onTap,
  });

  final String label;
  final String fontFamily;
  final IconData trailingIcon;
  final VoidCallback onTap;

  @override
  State<_PrimaryCta> createState() => _PrimaryCtaState();
}

class _PrimaryCtaState extends State<_PrimaryCta> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF8A2B), AppColors.orangePrimary],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.orangePrimary.withValues(alpha: 0.32),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: widget.onTap,
            onHighlightChanged: _setPressed,
            child: SizedBox(
              height: 54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(widget.trailingIcon, color: Colors.white, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

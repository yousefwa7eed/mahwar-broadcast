import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// «كيف تعمل محور؟» — شرح من ثلاث خطوات يملأ أسفل الرئيسية بمحتوى هادي
/// بلا أزرار إضافية أو تزاحم بصري مع الخدمات فوقه.
class HowItWorksCard extends StatelessWidget {
  const HowItWorksCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final steps =
        <({IconData icon, String title, String body, List<Color> colors})>[
      (
        icon: Icons.touch_app_rounded,
        title: l10n?.homeHowItWorksStep1Title ?? 'اطلب خدمتك',
        body:
            l10n?.homeHowItWorksStep1Body ??
            'حدد نوع المساعدة وموقعك، واختر المزوّد اللي يناسبك',
        // تدرّجات مطفيّة هادئة بنمط iOS: الحرف الأبيض هو ما يلمع، لا الخلفية.
        colors: const [Color(0xFFEFA36B), Color(0xFFD97B36)],
      ),
      (
        icon: Icons.price_check_rounded,
        title: l10n?.homeHowItWorksStep2Title ?? 'استلم السعر ووافق',
        body:
            l10n?.homeHowItWorksStep2Body ??
            'المزوّد يبعت سعره، وتوافق أو ترفض براحتك',
        colors: const [Color(0xFF8FC6A6), Color(0xFF599F7B)],
      ),
      (
        icon: Icons.route_rounded,
        title: l10n?.homeHowItWorksStep3Title ?? 'تابع وقيّم',
        body:
            l10n?.homeHowItWorksStep3Body ??
            'تابع وصول المزوّد، وبعد الخدمة قيّم التجربة',
        colors: const [Color(0xFF9AAEDD), Color(0xFF6579B8)],
      ),
    ];

    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n?.homeHowItWorksTitle ?? 'كيف يعمل محور؟',
            style: TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: dividerColor),
            ),
            child: Column(
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 58,
                      endIndent: 12,
                      color: dividerColor,
                    ),
                  _StepRow(
                    icon: steps[i].icon,
                    title: steps[i].title,
                    body: steps[i].body,
                    colors: steps[i].colors,
                    isDark: isDark,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final List<Color> colors;
  final bool isDark;

  const _StepRow({
    required this.icon,
    required this.title,
    required this.body,
    required this.colors,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        colors.first.withValues(alpha: 0.85),
                        colors.last.withValues(alpha: 0.85),
                      ]
                    : colors,
              ),
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

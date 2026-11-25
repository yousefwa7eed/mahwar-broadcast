import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// «إزاي تستقبل الطلبات؟» — ثلاث خطوات مختصرة أسفل لوحة المزوّد تشرح له
/// كيف تصله الطلبات وكيف يبني سمعته، بنفس أسلوب بطاقة «كيف يعمل محور؟»
/// عند العميل: تدرّجات مطفيّة هادئة وخط أبيض على الأيقونة.
class ProviderHowToReceiveCard extends StatelessWidget {
  const ProviderHowToReceiveCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final steps =
        <({IconData icon, String title, String body, List<Color> colors})>[
      (
        icon: Icons.toggle_on_rounded,
        title: l10n?.providerHowToReceiveStep1Title ?? 'خلّيك متاح',
        body:
            l10n?.providerHowToReceiveStep1Body ??
            'شغّل مفتاح النشاط عشان الطلبات القريبة توصلك في نفس اللحظة.',
        colors: const [Color(0xFF8FC6A6), Color(0xFF599F7B)],
      ),
      (
        icon: Icons.storefront_rounded,
        title: l10n?.providerHowToReceiveStep2Title ?? 'كمّل بياناتك',
        body:
            l10n?.providerHowToReceiveStep2Body ??
            'موقع ورشتك ومواعيد العمل وتخصصاتك بيساعدوا العملاء يلاقوك ويختاروك.',
        colors: const [Color(0xFF9AAEDD), Color(0xFF6579B8)],
      ),
      (
        icon: Icons.bolt_rounded,
        title: l10n?.providerHowToReceiveStep3Title ?? 'رد بسرعة وكمّل',
        body:
            l10n?.providerHowToReceiveStep3Body ??
            'الوصول في الوقت والرد السريع بيكسبوك تقييمات، والتقييمات بتجيب زباين.',
        colors: const [Color(0xFFEFA36B), Color(0xFFD97B36)],
      ),
    ];

    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.providerHowToReceiveTitle ?? 'إزاي تستقبل الطلبات؟',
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

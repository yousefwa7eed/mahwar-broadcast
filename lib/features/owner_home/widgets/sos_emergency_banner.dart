import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

class SosEmergencyBanner extends StatelessWidget {
  final VoidCallback? onPressed;

  /// طلب نشط قائم: يتحول الزر للأزرق ويفتح متابعة الطلب بدل نداء جديد.
  final bool isActive;

  const SosEmergencyBanner({super.key, this.onPressed, this.isActive = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isActive ? AppColors.sosBlue : AppColors.orangePrimary;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: GestureDetector(
        onTap: onPressed,
        // بطاقة سطح هادئة بإطار ملوّن رقيق: تبقى واضحة كزر طوارئ (حجم
        // وشعار كبيران) دون كتلة برتقالية مشبعة فوق الصفحة.
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: accent.withValues(alpha: 0.32)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                blurRadius: 18,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accent.withValues(alpha: 0.16),
                      accent.withValues(alpha: 0.07),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isActive
                      ? Icons.shield_moon_rounded
                      : Icons.emergency_share_rounded,
                  color: accent,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isActive
                          ? (l10n?.sosActiveTitle ?? 'لديك طلب نجدة نشط')
                          : (l10n?.sosEmergency ?? 'S.O.S طوارئ'),
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isActive
                          ? (l10n?.sosActiveSubtitle ?? 'اضغط لمتابعة الطلب')
                          : (l10n?.sosTapForHelp ?? 'اضغط للحصول على نجدة فورية'),
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                // سهم اتجاهي: يشير نحو جهة القراءة — في RTL (عربي) نحو اليسار،
                // وفي LTR (إنجليزي) نحو اليمين.
                Localizations.localeOf(context).languageCode == 'ar'
                    ? Icons.arrow_back_ios_rounded
                    : Icons.arrow_forward_ios_rounded,
                color: accent.withValues(alpha: 0.7),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

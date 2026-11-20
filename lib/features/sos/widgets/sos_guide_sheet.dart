import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة شرح صفحة النجدة: فكرة الصفحة ونقاطها الأساسية، بنفس نبرة الصفحة
/// ولونها الهادئ. تُفتح من أيقونة المعلومات في شريط الصفحة.
class SosGuideSheet extends StatelessWidget {
  final bool isDark;
  final AppLocalizations? l10n;

  const SosGuideSheet({super.key, required this.isDark, this.l10n});

  @override
  Widget build(BuildContext context) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final points = [
      l10n?.sosGuidePoint1 ?? '',
      l10n?.sosGuidePoint2 ?? '',
      l10n?.sosGuidePoint3 ?? '',
      l10n?.sosGuidePoint4 ?? '',
    ].where((point) => point.isNotEmpty).toList();

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.sosBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.help_outline_rounded,
                    size: 21,
                    color: AppColors.sosBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n?.sosGuideTitle ?? 'إزاي بتشتغل نجدة فورية؟',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              l10n?.sosGuideIntro ?? '',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 16),
            for (var i = 0; i < points.length; i++) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.sosBlue.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.sosBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      points[i],
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        height: 1.6,
                        color: primary,
                      ),
                    ),
                  ),
                ],
              ),
              if (i != points.length - 1) const SizedBox(height: 10),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.sosBlue,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  l10n?.sosGuideClose ?? 'فهمت',
                  style: const TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

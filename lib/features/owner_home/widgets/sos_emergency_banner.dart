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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: isActive
                ? AppColors.sosBlueGradient
                : const LinearGradient(
                    colors: [Color(0xFFFF6B00), Color(0xFFFF3B00)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                // ظل منتشر هادي بدل الهالة البرتقالية القوية التي كانت
                // ترسم شريطاً بلون البيج تحت البانر.
                color: (isActive ? AppColors.sosBlue : AppColors.orangePrimary)
                    .withValues(alpha: 0.18),
                blurRadius: 26,
                spreadRadius: -8,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isActive
                      ? Icons.shield_moon_rounded
                      : Icons.emergency_share_rounded,
                  color: Colors.white,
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
                        color: Colors.white,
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
                        color: Colors.white.withValues(alpha: 0.85),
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
                color: Colors.white.withValues(alpha: 0.7),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

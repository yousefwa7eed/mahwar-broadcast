import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';

/// رأس صفحة «ورشتي»: اسم الورشة والعنوان والسجل التجاري وأرقام الوحدات.
class OrgWorkshopHeader extends StatelessWidget {
  final MyOrg org;
  final bool isDark;

  const OrgWorkshopHeader({
    super.key,
    required this.org,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          org.workshopName,
          style: TextStyle(
            fontFamily: isArabic ? 'Zain' : 'Poppins',
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        if ((org.address ?? '').isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            org.address!,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              color: textSecondary,
            ),
          ),
        ],
        if ((org.commercialRegNo ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '${l10n?.orgCommercialRegLabel ?? 'السجل التجاري'}: ${org.commercialRegNo}',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _StatTile(
              isDark: isDark,
              icon: Icons.local_shipping_rounded,
              label: l10n?.orgStatUnits ?? 'الوحدات',
              value: '${org.unitsTotal}',
              color: AppColors.orangePrimary,
            ),
            _StatTile(
              isDark: isDark,
              icon: Icons.check_circle_outline_rounded,
              label: l10n?.orgStatActive ?? 'النشطة',
              value: '${org.unitsActive}',
              color: AppColors.success,
            ),
            _StatTile(
              isDark: isDark,
              icon: Icons.bolt_rounded,
              label: l10n?.orgStatAvailable ?? 'المتاحة',
              value: '${org.unitsAvailable}',
              color: AppColors.sosBlue,
            ),
            _StatTile(
              isDark: isDark,
              icon: Icons.person_add_alt_1_rounded,
              label: l10n?.orgStatRequests ?? 'طلبات معلّقة',
              value: '${org.pendingRequests}',
              color: AppColors.notifPending,
            ),
          ],
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatTile({
    required this.isDark,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    return Container(
      width: 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              fontSize: 11.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

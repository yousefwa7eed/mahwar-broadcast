import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';
import 'org_unit_card.dart';
import 'org_unit_editor_sheet.dart';

/// قسم الوحدات داخل صفحة «ورشتي»: قائمة الوحدات وأفعالها + زر إضافة وحدة
/// (للشركات فقط). الفردية تراها ملاحظة الوحدة الواحدة.
class OrgUnitsSection extends StatelessWidget {
  final MyOrg org;
  final List<OrgUnit> units;
  final bool isDark;
  final String? viewerId;
  final VoidCallback onChanged;

  const OrgUnitsSection({
    super.key,
    required this.org,
    required this.units,
    required this.isDark,
    required this.viewerId,
    required this.onChanged,
  });

  Future<void> _addUnit(BuildContext context) async {
    final saved = await showOrgUnitEditorSheet(context, org: org);
    if (saved) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: OrgSectionHeader(
                icon: Icons.local_shipping_outlined,
                title: l10n?.orgUnitsTab ?? 'الوحدات',
              ),
            ),
            if (org.isCompany)
              TextButton.icon(
                onPressed: () => _addUnit(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  l10n?.orgUnitAdd ?? 'إضافة وحدة',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (!org.isCompany)
          OrgSectionCard(
            isDark: isDark,
            children: [
              Text(
                l10n?.orgIndividualSingleUnitHint ??
                    'المؤسسة الفردية لها وحدة واحدة فقط، وتُدار من حساب المزوّد.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  height: 1.6,
                  color: textSecondary,
                ),
              ),
            ],
          )
        else if (units.isEmpty)
          OrgSectionCard(
            isDark: isDark,
            children: [
              Text(
                l10n?.orgNoUnits ??
                    'لا توجد وحدات بعد — من غير وحدات الحساب مش هيظهر للعملاء.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  color: textSecondary,
                ),
              ),
            ],
          )
        else
          for (final unit in units) ...[
            OrgUnitCard(
              unit: unit,
              org: org,
              isDark: isDark,
              viewerId: viewerId,
              onChanged: onChanged,
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

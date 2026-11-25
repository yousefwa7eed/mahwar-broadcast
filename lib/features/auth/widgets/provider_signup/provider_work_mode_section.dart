import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/vehicle_selection.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../vehicles/widgets/vehicle_selection_card.dart';
import 'provider_signup_controllers.dart';
import 'signup_form_style.dart';

/// إقرار طريقة عمل المزوّد الفردي: عربية ملكه، استعارة/تأجير، أو ورشة بلا
/// عربية. الاختيار هو اللي بيحدد ظهوره للعملاء، فلا يُترك بلا إجابة.
class ProviderWorkModeSection extends StatelessWidget {
  static const String ownVehicle = 'own_vehicle';
  static const String rental = 'rental';
  static const String workshopOnly = 'workshop_only';

  final ProviderSignupControllers controllers;
  final bool isArabic;
  final bool isDark;
  final String? workMode;
  final VehicleSelection? selection;
  final ValueChanged<String> onWorkModeChanged;
  final VoidCallback onPickVehicle;

  const ProviderWorkModeSection({
    super.key,
    required this.controllers,
    required this.isArabic,
    required this.isDark,
    required this.workMode,
    required this.selection,
    required this.onWorkModeChanged,
    required this.onPickVehicle,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SignupSectionCard(
      title: l10n?.providerWorkModeTitle ?? 'طريقة عملك',
      icon: Icons.work_outline_rounded,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        Text(
          l10n?.providerWorkModeBody ??
              'وضّح إزاي هتشتغل — ده اللي بيحدد ظهورك للعملاء.',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 12,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 12),
        _buildOption(
          value: ownVehicle,
          icon: Icons.directions_car_filled_rounded,
          title: l10n?.providerWorkModeOwn ?? 'عندي عربية خدمة ملكي',
          desc:
              l10n?.providerWorkModeOwnDesc ??
              'هتظهر للعملاء بعربيتك المسجلة اللي هتختارها تحت.',
        ),
        const SizedBox(height: 8),
        _buildOption(
          value: rental,
          icon: Icons.car_rental_rounded,
          title:
              l10n?.providerWorkModeRental ??
              'بستعير أو بستأجر حسب الطلب',
          desc:
              l10n?.providerWorkModeRentalDesc ??
              'هتظهر للعملاء، والعربية بتتنسق عند تأكيد الطلب.',
        ),
        const SizedBox(height: 8),
        _buildOption(
          value: workshopOnly,
          icon: Icons.home_repair_service_rounded,
          title:
              l10n?.providerWorkModeWorkshop ??
              'مفيش عربية خدمة — شغل ورشة/معدات',
          desc:
              l10n?.providerWorkModeWorkshopDesc ??
              'ظهورك بموقع الورشة فقط، ومش هتستلم طلبات طوارئ.',
        ),
        if (workMode == ownVehicle) ...[
          const SizedBox(height: 14),
          VehicleSelectionCard(
            selection: selection,
            onTap: onPickVehicle,
            placeholder:
                l10n?.providerServiceVehiclePick ?? 'اختيار سيارة الخدمة',
          ),
          if (selection == null) ...[
            const SizedBox(height: 8),
            Text(
              l10n?.providerServiceVehicleBody ??
                  'اختر ماركة وموديل وسنة سيارتك من مكتبة سيارات الخدمة',
              style: TextStyle(
                fontFamily: isArabic ? 'Cairo' : 'Poppins',
                fontSize: 12,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextFormField(
            controller: controllers.vehicleSpecs,
            keyboardType: TextInputType.text,
            decoration: signupInputDecoration(
              label:
                  l10n?.vehicleSpecs ??
                  (isArabic ? 'مواصفات إضافية' : 'Additional Specs'),
              hintText: l10n?.providerVehicleSpecsHint ?? 'مثال: ونش هيدروليك',
              icon: Icons.minor_crash_outlined,
              isDark: isDark,
            ),
          ),
        ],
        if (workMode == workshopOnly) ...[
          const SizedBox(height: 10),
          _buildHint(
            l10n?.providerWorkModeWorkshopLockedNote ??
                'طبيعة العمل هتتقفل على «ورشة فقط».',
          ),
        ],
        const SizedBox(height: 10),
        _buildHint(
          l10n?.providerWorkModeNoVehicleNote ??
              'من غير تسجيل عربية خدمة، حسابك مش هيظهر للعملاء في الطلبات القريبة.',
        ),
      ],
    );
  }

  Widget _buildOption({
    required String value,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final selected = workMode == value;

    return Material(
      color: selected
          ? AppColors.orangePrimary.withValues(alpha: 0.10)
          : (isDark ? Colors.white : Colors.grey).withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onWorkModeChanged(value),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.orangePrimary : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? AppColors.orangePrimary : secondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      desc,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        height: 1.4,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected
                    ? AppColors.orangePrimary
                    : secondary.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHint(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 15, color: AppColors.orangePrimary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              fontSize: 11.5,
              height: 1.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// تنبيه حساب المؤسسة: الظهور للعملاء بيبدأ من الوحدات، لا من الحساب نفسه.
class ProviderOrgUnitsNotice extends StatelessWidget {
  final bool isArabic;
  final bool isDark;

  const ProviderOrgUnitsNotice({
    super.key,
    required this.isArabic,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SignupSectionCard(
      title: l10n?.providerOrgUnitsNoticeTitle ?? 'وحدات المؤسسة',
      icon: Icons.local_shipping_outlined,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        Text(
          l10n?.providerOrgUnitsNoticeBody ??
              'حساب المؤسسة بيظهر للعملاء من خلال وحداته: كل وحدة عربية + سواق + تخصص. '
                  'ضيف أول وحدة من لوحة المؤسسة بعد التسجيل — من غير وحدات مفعّلة، الحساب مش هيستلم طلبات.',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 12,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
      ],
    );
  }
}

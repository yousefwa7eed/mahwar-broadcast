import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/vehicle_selection.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../vehicles/widgets/vehicle_selection_card.dart';
import 'provider_signup_controllers.dart';
import 'signup_form_style.dart';

/// سيارة الخدمة: تبديل «لدي سيارة» ثم اختيارها من مكتبة سيارات الخدمة بنفس
/// معالج العميل (ماركة ← موديل ← سنة ← فئة ← لون ← لوحة).
class ProviderVehicleSection extends StatelessWidget {
  final ProviderSignupControllers controllers;
  final bool isArabic;
  final bool isDark;
  final bool hasVehicle;
  final VehicleSelection? selection;
  final ValueChanged<bool> onHasVehicleChanged;
  final VoidCallback onPickVehicle;

  const ProviderVehicleSection({
    super.key,
    required this.controllers,
    required this.isArabic,
    required this.isDark,
    required this.hasVehicle,
    required this.selection,
    required this.onHasVehicleChanged,
    required this.onPickVehicle,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SignupSectionCard(
      title: l10n?.signupVehicleSection ?? 'سيارتك',
      icon: Icons.directions_car_outlined,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        Row(
          children: [
            const Icon(
              Icons.fire_truck_outlined,
              color: AppColors.orangePrimary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n?.hasVehicle ??
                    (isArabic
                        ? 'هل لديك سيارة خدمة مجهزة؟'
                        : 'Has Service Vehicle?'),
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
            Switch(
              value: hasVehicle,
              activeTrackColor: AppColors.orangePrimary,
              onChanged: onHasVehicleChanged,
            ),
          ],
        ),
        if (hasVehicle) ...[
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
      ],
    );
  }
}
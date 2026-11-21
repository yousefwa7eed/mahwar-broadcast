import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/auth/national_id_utils.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import 'provider_signup_controllers.dart';
import 'signup_form_style.dart';

class ProviderPersonalSection extends StatelessWidget {
  final ProviderSignupControllers controllers;
  final bool isArabic;
  final bool isDark;

  const ProviderPersonalSection({
    super.key,
    required this.controllers,
    required this.isArabic,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SignupSectionCard(
      title: l10n?.editPersonalInfo ?? 'البيانات الشخصية',
      icon: Icons.person_outline_rounded,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        TextFormField(
          controller: controllers.name,
          keyboardType: TextInputType.name,
          decoration: signupInputDecoration(
            label:
                l10n?.fullName ??
                (isArabic ? 'الاسم رباعي (المسئول)' : 'Full Name'),
            icon: Icons.person_rounded,
            isDark: isDark,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n?.providerFullNameRequired ?? 'يرجى إدخال الاسم رباعي';
            }
            if (value.trim().split(' ').length < 3) {
              return l10n?.providerNameAtLeast3 ??
                  'يرجى كتابة الاسم الثلاثي على الأقل';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: controllers.phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: signupInputDecoration(
            label:
                l10n?.phoneNumber ??
                (isArabic ? 'رقم الهاتف' : 'Phone Number'),
            hintText: '01xxxxxxxxx',
            icon: Icons.phone_android_rounded,
            isDark: isDark,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n?.providerEnterPhone ?? 'يرجى إدخال رقم الهاتف';
            }
            if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(value.trim())) {
              return l10n?.providerInvalidPhone ??
                  'رقم هاتف مصري غير صحيح (11 رقم)';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: controllers.nationalId,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 14,
          decoration: signupInputDecoration(
            label:
                '${l10n?.nationalId ?? (isArabic ? 'الرقم القومي' : 'National ID')} *',
            hintText:
                l10n?.providerNationalIdHint ?? '14 رقم قومي مدون في البطاقة',
            helperText:
                l10n?.providerNationalIdHelper ??
                'إجباري لمزودي الخدمة لتوثيق الحساب والأمان',
            helperColor: AppColors.orangePrimary,
            icon: Icons.badge_outlined,
            isDark: isDark,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n?.providerNationalIdRequired ??
                  'الرقم القومي إجباري لمزودي الخدمة';
            }
            if (!NationalIdUtils.isValid(value)) {
              return l10n?.nationalIdInvalid ??
                  (isArabic ? 'الرقم القومي غير صحيح' : 'Invalid national ID');
            }
            return null;
          },
        ),
      ],
    );
  }
}

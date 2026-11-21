import 'package:flutter/material.dart';
import '../../../../l10n/app_localizations.dart';
import 'provider_signup_controllers.dart';
import 'signup_form_style.dart';

class ProviderSecuritySection extends StatefulWidget {
  final ProviderSignupControllers controllers;
  final bool isArabic;
  final bool isDark;

  const ProviderSecuritySection({
    super.key,
    required this.controllers,
    required this.isArabic,
    required this.isDark,
  });

  @override
  State<ProviderSecuritySection> createState() =>
      _ProviderSecuritySectionState();
}

class _ProviderSecuritySectionState extends State<ProviderSecuritySection> {
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = widget.isArabic;
    final isDark = widget.isDark;
    final controllers = widget.controllers;

    return SignupSectionCard(
      title: l10n?.changePassword ?? 'كلمة المرور والأمان',
      icon: Icons.lock_outline_rounded,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        TextFormField(
          controller: controllers.password,
          obscureText: _obscurePassword,
          decoration: signupInputDecoration(
            label:
                l10n?.password ?? (isArabic ? 'كلمة المرور' : 'Password'),
            icon: Icons.lock_rounded,
            isDark: isDark,
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
            ),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return l10n?.providerEnterPassword ?? 'يرجى إدخال كلمة المرور';
            }
            if (value.length < 6) {
              return l10n?.providerPasswordTooShort ??
                  'كلمة المرور يجب أن لا تقل عن 6 خانات';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: controllers.confirmPassword,
          obscureText: _obscureConfirmPassword,
          decoration: signupInputDecoration(
            label:
                l10n?.confirmPassword ??
                (isArabic ? 'تأكيد كلمة المرور' : 'Confirm Password'),
            icon: Icons.lock_outline_rounded,
            isDark: isDark,
            suffixIcon: IconButton(
              icon: Icon(
                _obscureConfirmPassword
                    ? Icons.visibility_off
                    : Icons.visibility,
              ),
              onPressed: () {
                setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                );
              },
            ),
          ),
          validator: (value) {
            if (value != controllers.password.text) {
              return l10n?.passwordsDoNotMatch ?? 'كلمتا المرور غير متطابقتان';
            }
            return null;
          },
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_cubit.dart';
import '../../../core/auth/national_id_utils.dart';
import '../../../core/auth/phone_utils.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/settings/app_settings_cubit.dart';
import '../../../l10n/app_localizations.dart';
import 'provider_signup/provider_personal_section.dart';
import 'provider_signup/provider_security_section.dart';
import 'provider_signup/provider_signup_controllers.dart';

/// نموذج تسجيل السائق: البيانات الشخصية + كلمة المرور + الموافقة على الشروط.
/// الانضمام لمؤسسة يحدث بعد الدخول من رئيسية السائق بكود المؤسسة، فالحساب هنا
/// مستقل عن أي مؤسسة.
class DriverSignupFormWidget extends StatefulWidget {
  const DriverSignupFormWidget({super.key});

  @override
  State<DriverSignupFormWidget> createState() =>
      _DriverSignupFormWidgetState();
}

class _DriverSignupFormWidgetState extends State<DriverSignupFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = ProviderSignupControllers();

  bool _agreedToTerms = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _controllers.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context);

    if (!_agreedToTerms) {
      AppMessenger.showToast(
        context,
        l10n?.providerAgreeTermsPrompt ??
            'يجب الموافقة على الشروط والأحكام وميثاق الخدمة',
        background: AppColors.error,
      );
      return;
    }

    setState(() => _isLoading = true);

    final normalizedPhone = PhoneUtils.normalize(
      _controllers.phone.text.trim(),
    );

    context.read<AuthCubit>().signUp(
      email: '$normalizedPhone@mahwar.app',
      password: _controllers.password.text,
      fullName: _controllers.name.text.trim(),
      phoneNumber: normalizedPhone,
      role: 'driver',
      nationalId: NationalIdUtils.normalize(
        _controllers.nationalId.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isDark = settings.themeMode == ThemeMode.dark;
    final isArabic = settings.locale.languageCode == 'ar';
    final l10n = AppLocalizations.of(context);

    return Form(
      key: _formKey,
      child: Column(
        children: [
          ProviderPersonalSection(
            controllers: _controllers,
            isArabic: isArabic,
            isDark: isDark,
            isDriver: true,
          ),
          const SizedBox(height: 16),
          ProviderSecuritySection(
            controllers: _controllers,
            isArabic: isArabic,
            isDark: isDark,
          ),
          const SizedBox(height: 16),
          _buildTermsCard(l10n, isArabic, isDark),
          const SizedBox(height: 24),
          _buildSubmitButton(l10n, isArabic, _isLoading),
          const SizedBox(height: 20),
          _buildLoginRow(l10n, isArabic),
        ],
      ),
    );
  }

  Widget _buildTermsCard(
    AppLocalizations? l10n,
    bool isArabic,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: _agreedToTerms,
            activeColor: AppColors.orangePrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            onChanged: (value) {
              setState(() => _agreedToTerms = value ?? false);
            },
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _agreedToTerms = !_agreedToTerms),
              child: Text(
                l10n?.driverSignupTerms ??
                    (isArabic
                        ? 'أوافق على الشروط والأحكام وسياسة السائقين'
                        : 'I agree to the Terms & Conditions and the Driver Policy'),
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 13,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton(
    AppLocalizations? l10n,
    bool isArabic,
    bool isLoading,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.orangePrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: isLoading ? null : _submitForm,
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.4,
                ),
              )
            : Text(
                l10n?.signup ?? 'إنشاء حساب جديد',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildLoginRow(AppLocalizations? l10n, bool isArabic) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          l10n?.alreadyHaveAccount ?? 'لديك حساب بالفعل؟',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
        TextButton(
          onPressed: () => context.go('/login?role=driver'),
          child: Text(
            l10n?.login ?? (isArabic ? 'تسجيل الدخول' : 'Login'),
            style: TextStyle(
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.orangePrimary,
            ),
          ),
        ),
      ],
    );
  }
}

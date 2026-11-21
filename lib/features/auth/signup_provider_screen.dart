import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_cubit.dart';
import '../../core/auth/home_route.dart';
import '../../core/auth/signup_error_mapper.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/settings/app_settings_state.dart';
import '../../core/widgets/legal_footer.dart';
import '../../core/widgets/support_dialog.dart';
import '../../l10n/app_localizations.dart';
import 'widgets/error_dialog.dart';
import 'widgets/provider_signup_form_widget.dart';
import 'otp_navigation.dart';

class SignupProviderScreen extends StatelessWidget {
  const SignupProviderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          // الحارس يضمن أن شاشة التسجيل ليست هي التي تتحرك أثناء/بعد فتح
          // شاشة OTP فوقها — شاشة OTP هي المسؤولة عن التنقل بعد التحقق.
          if (!isTopmostRoute(context, '/signup')) return;
          continueToPhoneVerification(
            context,
            'provider',
            state.user.userMetadata?['phone_number'] as String?,
          );
        } else if (state is AuthError) {
          showErrorDialog(
            context,
            mapSignupError(state.message, AppLocalizations.of(context)),
          );
        }
      },
      child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
        builder: (context, settings) {
          final isDarkMode = settings.themeMode == ThemeMode.dark;
          final isArabic = settings.locale.languageCode == 'ar';
          final l10n = AppLocalizations.of(context);

          return Scaffold(
            backgroundColor: isDarkMode ? const Color(0xFF121212) : Colors.white,
            appBar: AppBar(
              backgroundColor: isDarkMode
                  ? const Color(0xFF1E1E1E)
                  : Colors.white,
              elevation: 0,
              leading: IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_rounded,
                  color: isDarkMode ? Colors.white : const Color(0xFF1E1E1E),
                ),
                onPressed: () => context.pop(),
              ),
              title: Text(
                l10n?.signupProviderAccountTitle ?? 'حساب مقدم خدمة جديد',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? Colors.white : const Color(0xFF1E1E1E),
                ),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.signupProviderTitle ??
                          'انضم لشبكة مزودي خدمة محور',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Zain' : 'Poppins',
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFF6B00),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n?.signupProviderSubtitle ??
                          'سجل بيانات ورشتك أو خدماتك لتلقي طلبات طوارئ الطرق في نطاقك المباشر',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const ProviderSignupFormWidget(),
                    const SizedBox(height: 24),
                    LegalFooter(
                      textColor: isDarkMode
                          ? Colors.white70
                          : Colors.grey.shade600,
                      isArabic: isArabic,
                      onSupportTap: () => showSupportDialog(context),
                      onTermsTap: () => context.push('/terms'),
                      onPrivacyTap: () => context.push('/privacy'),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

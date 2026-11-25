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
import 'widgets/driver_signup_form_widget.dart';
import 'widgets/error_dialog.dart';
import 'otp_navigation.dart';

class SignupDriverScreen extends StatelessWidget {
  const SignupDriverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          // شاشة OTP قد تكون مدفوعة فوق التسجيل — لا تتنقل إلا إن كانت هذه
          // هي الشاشة الظاهرة فعلًا.
          if (!isTopmostRoute(context, '/signup')) return;
          continueToPhoneVerification(
            context,
            'driver',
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
                l10n?.driverSignupAccountTitle ?? 'حساب سائق جديد',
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
                      l10n?.driverSignupHeaderTitle ??
                          'انضم كسائق إلى مؤسستك',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Zain' : 'Poppins',
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFFF6B00),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n?.driverSignupSubtitle ??
                          'أنشئ حسابك أولًا، ثم أدخل كود المؤسسة من شاشة رئيسية السائق لتنضم إليها بعد موافقتها.',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontSize: 14,
                        color: Colors.grey.shade600,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const DriverSignupFormWidget(),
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

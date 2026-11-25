import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/auth/provider_onboarding_store.dart';
import '../../core/constants/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../profile/widgets/working_hours_editor.dart';
import 'widgets/provider_profile_review_step.dart';

/// الإعداد الأولي للمزوّد الجديد: ساعات العمل أولًا، ثم مراجعة البيانات
/// الشخصية وتأكيدها. لا يُحفظ أي شيء على الخادم هنا عدا جدول
/// `provider_schedules` (من المحرر)؛ علم الإتمام محلي في
/// [ProviderOnboardingStore].
class ProviderOnboardingScreen extends StatefulWidget {
  const ProviderOnboardingScreen({super.key});

  @override
  State<ProviderOnboardingScreen> createState() =>
      _ProviderOnboardingScreenState();
}

class _ProviderOnboardingScreenState extends State<ProviderOnboardingScreen> {
  int _step = 0;
  bool _isSubmitting = false;

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;

  Future<void> _finish() async {
    if (_isSubmitting) return;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      context.go('/select-user-type');
      return;
    }

    setState(() => _isSubmitting = true);
    await ProviderOnboardingStore.instance.markDone(userId);
    if (!mounted) return;
    context.go('/home/provider');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary =
        _isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        _isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor:
          _isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: _step == 1
            ? IconButton(
                icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
                onPressed: () => setState(() => _step = 0),
              )
            : null,
        title: Text(
          _step == 0
              ? (l10n?.workingHours ?? 'ساعات العمل')
              : (l10n?.reviewYourData ?? 'مراجعة بياناتك'),
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: _StepBar(isActive: true, isDark: _isDark),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _StepBar(isActive: _step == 1, isDark: _isDark),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n?.onboardingStepOf(_step + 1) ??
                  'الخطوة ${_step + 1} من 2',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                color: secondary,
              ),
            ),
          ),
          Expanded(
            child: _step == 0
                ? WorkingHoursEditor(
                    requireOpenDay: true,
                    ctaLabel: l10n?.nextStep ?? 'التالي',
                    onSaved: () => setState(() => _step = 1),
                  )
                : ProviderProfileReviewStep(
                    isSubmitting: _isSubmitting,
                    onConfirm: _finish,
                  ),
          ),
        ],
      ),
    );
  }
}

class _StepBar extends StatelessWidget {
  final bool isActive;
  final bool isDark;

  const _StepBar({required this.isActive, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: isActive
            ? AppColors.orangePrimary
            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

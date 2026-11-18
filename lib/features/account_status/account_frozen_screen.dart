import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/auth/logout_coordinator.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/auth/role_gate.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/app_messenger.dart';
import '../../l10n/app_localizations.dart';

/// بوابة الحساب المجمّد: يُحوَّل إليها بعد الدخول لو كان `profiles.frozen_at`
/// مملوءًا — فلا يدخل التطبيق قبل أن يقرّر: يرجع حسابه (يقظة فورية، بلا OTP
/// لأن التجميد فعل صاحبه) أو يسجّل الخروج.
class AccountFrozenScreen extends StatefulWidget {
  const AccountFrozenScreen({super.key});

  @override
  State<AccountFrozenScreen> createState() => _AccountFrozenScreenState();
}

class _AccountFrozenScreenState extends State<AccountFrozenScreen> {
  bool _reactivating = false;

  Future<void> _reactivate() async {
    if (_reactivating) return;
    setState(() => _reactivating = true);
    final l10n = AppLocalizations.of(context);
    try {
      await Supabase.instance.client.rpc('reactivate_account');
      if (!mounted) return;
      final profileCubit = context.read<ProfileCubit>();
      await profileCubit.loadProfile();
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.frozenGateSuccess ?? 'أهلًا بيك تاني في محور',
      );
      final profile = profileCubit.state;
      final role = profile is ProfileLoaded ? profile.profile.role : null;
      context.go(AppRole.tryParse(role)?.homeRoute ?? '/select-user-type');
    } catch (_) {
      if (!mounted) return;
      setState(() => _reactivating = false);
      AppMessenger.showToast(
        context,
        l10n?.frozenGateReactivateFailed ??
            'تعذّر تفعيل الحساب. حاول مرة أخرى.',
        background: AppColors.error,
      );
    }
  }

  Future<void> _signOut() async {
    await LogoutCoordinator().logout(
      context: context,
      resetProfile: () => context.read<ProfileCubit>().reset(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.orangePrimary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pause_circle_outline_rounded,
                    size: 46,
                    color: AppColors.orangePrimary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n?.frozenGateTitle ?? 'حسابك متجمّد مؤقتًا',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n?.frozenGateBody ??
                      'جمّدت حسابك بنفسك. بياناتك وتقييماتك وتاريخك محفوظة زي ما هي — اضغط «رجّع حسابي» عشان ترجع تستخدم محور تاني.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    height: 1.6,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _reactivating ? null : _reactivate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _reactivating
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            l10n?.frozenGateReactivate ?? 'رجّع حسابي',
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _reactivating ? null : _signOut,
                  style: TextButton.styleFrom(foregroundColor: secondary),
                  child: Text(
                    l10n?.frozenGateSignOut ?? 'تسجيل الخروج',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

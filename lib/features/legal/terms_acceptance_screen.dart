import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_cubit.dart';
import '../../core/auth/role_gate.dart';
import '../../core/auth/terms_acceptance_store.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/support_dialog.dart';
import '../../l10n/app_localizations.dart';

/// شاشة إقرار قواعد الاستخدام عند أول دخول لكل حساب على هذا الجهاز.
///
/// الإقرار يُحفظ محليًا ([TermsAcceptanceStore]) ثم يكمل المستخدم إلى رئيسية
/// دوره. الروابط الثلاثة تفتح النصوص الكاملة دون الخروج من الشاشة.
class TermsAcceptanceScreen extends StatefulWidget {
  const TermsAcceptanceScreen({super.key});

  @override
  State<TermsAcceptanceScreen> createState() => _TermsAcceptanceScreenState();
}

class _TermsAcceptanceScreenState extends State<TermsAcceptanceScreen> {
  bool _accepted = false;
  bool _saving = false;

  Future<void> _accept() async {
    if (_saving) return;
    setState(() {
      _accepted = true;
      _saving = true;
    });

    final cubit = context.read<AuthCubit>();
    final userId = cubit.currentUserId;
    if (userId != null) {
      await TermsAcceptanceStore.instance.accept(userId);
    }

    // نبضة قصيرة تسمح للمستخدم برؤية علامة الصح قبل الانتقال.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    var role = AppRole.tryParse(cubit.cachedRole);
    if (role == null) {
      try {
        role = AppRole.tryParse(await cubit.resolveCurrentRole());
      } catch (_) {
        role = null;
      }
    }
    if (!mounted) return;
    context.go(role?.homeRoute ?? '/splash');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.orangePrimary.withValues(
                            alpha: 0.12,
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.orangePrimary,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        l10n?.termsAcceptanceTitle ?? 'قواعد استخدام محور',
                        style: TextStyle(
                          fontFamily: 'Zain',
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n?.termsAcceptanceBody ??
                            'قبل ما تبدأ، اطّلع على شروط الاستخدام وسياسة الخصوصية ومعايير الاستخدام. ضغطك على «موافق» معناه إنك قرأتها وبتلتزم بيها.',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.5,
                          height: 1.7,
                          color: secondary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildPoints(l10n, isDark, primary, secondary),
                      const SizedBox(height: 22),
                      _buildLinks(l10n, secondary),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _saving ? null : _accept,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accepted
                        ? AppColors.success
                        : AppColors.orangePrimary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.success,
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          color: _accepted ? Colors.white : Colors.transparent,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: _accepted
                            ? const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: AppColors.success,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _accepted
                            ? (l10n?.termsAcceptedCta ?? 'تم الإقرار، يلا نبدأ')
                            : (l10n?.termsAcceptanceAgree ??
                                  'موافق على القواعد'),
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPoints(
    AppLocalizations? l10n,
    bool isDark,
    Color primary,
    Color secondary,
  ) {
    final points = <String>[
      l10n?.termsAcceptancePoint1 ??
          'تعامل باحترام مع الطرف الآخر، والبلاغات الكاذبة ليها إجراء.',
      l10n?.termsAcceptancePoint2 ??
          'اكتب بيانات صحيحة عن العربية والعطل — الإدارة بتوثّق التقييمات والطلبات.',
      l10n?.termsAcceptancePoint3 ??
          'الأدمن بيراجع الشكاوى والتقييمات، وبياناتك محفوظة حسب سياسة الخصوصية.',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < points.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.check_circle_outline_rounded,
                    size: 17,
                    color: AppColors.orangePrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    points[i],
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      height: 1.6,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLinks(AppLocalizations? l10n, Color secondary) {
    final links = <(String, VoidCallback)>[
      (
        l10n?.supportLink ?? 'الدعم',
        () => showSupportDialog(context),
      ),
      (l10n?.privacyPolicy ?? 'سياسة الخصوصية', () => context.push('/privacy')),
      (
        l10n?.standardsAction ?? 'معايير الاستخدام',
        () => context.push('/standards'),
      ),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (label, onTap) in links)
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: secondary.withValues(alpha: 0.3)),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

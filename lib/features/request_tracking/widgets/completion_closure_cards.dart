import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة قرار العميل عند «بانتظار تأكيد الإغلاق»: الطلب لا يُغلق إلا بردّه —
/// إما «تمّت بشكل مرضي» أو «عندي مشكلة» (شكوى إلزامية تُغلق الطلب أيضًا).
class OwnerCompletionChoiceCard extends StatelessWidget {
  final Color accent;
  final bool isActing;
  final VoidCallback? onConfirm;
  final VoidCallback? onProblem;

  const OwnerCompletionChoiceCard({
    super.key,
    required this.accent,
    required this.isActing,
    this.onConfirm,
    this.onProblem,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.task_alt_rounded, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n?.completionChoiceTitle ?? 'المزوّد أكّد إنه خلّص الخدمة',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n?.completionChoiceBody ??
                'الطلب هيتقفل بعد ردّك. أكّد الإغلاق لو الخدمة تمّت، أو بلّغ لو فيه مشكلة — البلاغ يوصل للإدارة بس.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              height: 1.7,
              color: secondary,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: isActing ? null : onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 20),
              label: Text(
                l10n?.completionChoiceGood ?? 'تمّت بشكل مرضي',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: isActing ? null : onProblem,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.flag_outlined, size: 19),
              label: Text(
                l10n?.completionChoiceProblem ?? 'عندي مشكلة',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة المزوّد وهو في «بانتظار تأكيد العميل»: توضح أن الإغلاق في يد
/// العميل، وتفتح باب شكوى «تعليق الإغلاق» بعد ساعة بلا رد.
class ProviderAwaitingClosureCard extends StatelessWidget {
  final Order order;
  final bool isActing;
  final VoidCallback? onStallComplaint;

  const ProviderAwaitingClosureCard({
    super.key,
    required this.order,
    required this.isActing,
    this.onStallComplaint,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  color: AppColors.warning,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n?.providerAwaitingClosureTitle ??
                      'بانتظار تأكيد العميل',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            l10n?.providerAwaitingClosureBody ??
                'الإغلاق في إيد العميل — تابعه عشان العملية تتحسبلك. لو ماردّش بعد ساعة تقدر تقدّم شكوى والإدارة بتتصرف.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              height: 1.7,
              color: secondary,
            ),
          ),
          if (order.isCompletionOverdue) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: OutlinedButton.icon(
                onPressed: isActing ? null : onStallComplaint,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.report_gmailerrorred_rounded, size: 19),
                label: Text(
                  l10n?.providerStallComplaint ??
                      'العميل مش بيرد — قدّم شكوى',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

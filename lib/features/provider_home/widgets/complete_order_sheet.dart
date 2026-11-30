import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

enum CompleteOrderChoice { confirm, reportProblem }

/// ورقة «أتممت الخدمة؟» عند المزوّد — الإغلاق ثنائي الطرف: الزر الأساسي
/// يرسل طلب تأكيد الإغلاق للعميل، والثانوي يفتح بلاغاً في العميل يصل للإدارة.
Future<CompleteOrderChoice?> showCompleteOrderSheet(BuildContext context) {
  return showModalBottomSheet<CompleteOrderChoice>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CompleteOrderSheet(),
  );
}

class _CompleteOrderSheet extends StatelessWidget {
  const _CompleteOrderSheet();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: secondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.done_all_rounded,
                    color: AppColors.success,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n?.providerCompleteSheetTitle ?? 'أتممت الخدمة؟',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: secondary),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n?.providerCompleteSheetBody ??
                  'هيتبعت للعميل طلب تأكيد الإغلاق. الطلب بيتقفل بردّه — تابعه لحد ما يأكّد، والعملية بتتحسبلك بعد الإغلاق.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                height: 1.7,
                color: secondary,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  CompleteOrderChoice.confirm,
                ),
                icon: const Icon(Icons.task_alt_rounded, size: 20),
                label: Text(
                  l10n?.providerCompleteSheetConfirm ??
                      'أتممت — اطلب تأكيد العميل',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).pop(
                  CompleteOrderChoice.reportProblem,
                ),
                icon: const Icon(
                  Icons.flag_outlined,
                  size: 19,
                  color: AppColors.error,
                ),
                label: Text(
                  l10n?.providerCompleteSheetReport ??
                      'الإبلاغ عن مشكلة في العميل',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.error,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

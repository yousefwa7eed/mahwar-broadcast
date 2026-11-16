import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// صف الإقرار الصريح بكلام المزوّد: زر واحد هادئ يتحول لعلامة تحقق بعد
/// التسجيل، ولا يُشترط إلا حين أرسل المزوّد فعلاً ما يُقرّ به.
///
/// مشترك بين شاشة التتبع وبطاقة الطلب النشط في الرئيسية — فالإقرار يُطلب
/// في المكانين بنفس الشكل، وزر القبول يبقى مقفولاً حتى يُسجَّل على الخادم.
class OfferAckTile extends StatelessWidget {
  const OfferAckTile({
    super.key,
    required this.acknowledged,
    required this.isDark,
    this.onTap,
  });

  final bool acknowledged;
  final bool isDark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final muted = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Material(
      color: acknowledged
          ? AppColors.success.withValues(alpha: 0.10)
          : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: acknowledged ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: acknowledged
                  ? AppColors.success.withValues(alpha: 0.35)
                  : border,
            ),
          ),
          child: Row(
            children: [
              Icon(
                acknowledged
                    ? Icons.verified_rounded
                    : Icons.check_circle_outline_rounded,
                size: 20,
                color: acknowledged ? AppColors.success : muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  acknowledged
                      ? (l10n?.ownerAckOfferDone ??
                            'تم تسجيل موافقتك على كلام المزوّد')
                      : (l10n?.ownerAckOfferButton ?? 'أوافق على ما ذكره المزوّد'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                    color: acknowledged
                        ? AppColors.success
                        : (isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

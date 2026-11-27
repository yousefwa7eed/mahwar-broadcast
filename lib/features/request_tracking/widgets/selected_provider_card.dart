import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/avatar_config.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../../l10n/app_localizations.dart';

/// المزوّد الذي أُرسل إليه الطلب — يظهر أثناء انتظار ردّه حتى يعرف العميل
/// عند مَن طلبه ويتواصل معه إن احتاج، بدل انتظار بطاقة العرض.
class SelectedProviderCard extends StatelessWidget {
  final String providerName;
  final String workshopName;
  final String? avatarId;
  final String? avatarUrl;

  /// حالة الاتصال كما يراها الخادم — null حتى تُحمَّل بيانات المزوّد.
  final bool? isOnline;

  /// مرّ على تسجيل المزوّد يومان — تُعرض العلامة الزرقاء بجوار اسمه.
  final bool isVerified;

  final VoidCallback? onCall;

  const SelectedProviderCard({
    super.key,
    required this.providerName,
    this.workshopName = '',
    this.avatarId,
    this.avatarUrl,
    this.isOnline,
    this.isVerified = false,
    this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final workshop = workshopName.trim();
    final title = workshop.isEmpty ? providerName.trim() : workshop;
    final fullName = providerName.trim();
    final showFullName = fullName.isNotEmpty && fullName != title;
    final online = isOnline;
    final statusColor = online == false ? secondary : AppColors.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          AvatarWidget(
            avatarId: avatarId,
            role: 'provider',
            size: 46,
            photoUrl: avatarUrl,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.selectedProviderLabel ?? 'المزوّد المختار',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title.isEmpty ? '—' : title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Zain',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 5),
                      const VerifiedBadge(size: 16),
                    ],
                  ],
                ),
                if (showFullName) ...[
                  const SizedBox(height: 1),
                  Text(
                    fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: secondary,
                    ),
                  ),
                ],
                if (online != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          online
                              ? (l10n?.availableNow ?? 'متاح الآن')
                              : (l10n?.availabilityOfflineTitle ??
                                  'غير متاح حالياً'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (onCall != null) ...[
            const SizedBox(width: 8),
            Material(
              color: AppColors.success.withValues(alpha: 0.10),
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: onCall,
                tooltip: l10n?.call ?? 'اتصال مباشر',
                icon: const Icon(
                  Icons.call_rounded,
                  size: 20,
                  color: AppColors.success,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

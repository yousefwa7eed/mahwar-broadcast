import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/utils/distance_format.dart';
import '../../../l10n/app_localizations.dart';
import '../sos_api.dart';

/// بطاقة المزوّد في شاشتي النجدة (معاينة قبل الإرسال، وبعد القبول).
///
/// لا تعرض الرقم إلا حين ترسله الشاشة فعلياً بعد القبول — قبل ذلك يكون
/// `phoneNumber` فارغاً من الخادم أصلاً.
class SosProviderCard extends StatelessWidget {
  const SosProviderCard({
    super.key,
    required this.provider,
    this.title,
    this.onCall,
  });

  final SosProviderInfo provider;
  final String? title;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final name = provider.displayName ??
        (l10n?.sosProviderFallbackName ?? 'مزوّد النجدة');
    final rating = provider.avgRating;
    final distance = formatApproxDistance(
      provider.distanceMeters,
      meterUnit: l10n?.m ?? 'م',
      kmUnit: l10n?.km ?? 'كم',
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AvatarWidget(
                avatarId: provider.avatarId,
                photoUrl: provider.avatarUrl,
                role: 'provider',
                size: 52,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Text(
                        title!,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                    if (rating != null && provider.ratingCount > 0) ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              l10n?.sosPreviewRating(
                                    rating.toStringAsFixed(1),
                                    '${provider.ratingCount}',
                                  ) ??
                                  '${rating.toStringAsFixed(1)} (${provider.ratingCount} تقييم)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Chip(
                icon: Icons.straighten_rounded,
                label: l10n?.sosPreviewDistance(distance) ?? distance,
              ),
              if (provider.etaMinutes != null)
                _Chip(
                  icon: Icons.schedule_rounded,
                  label: l10n?.sosPreviewEta('${provider.etaMinutes}') ??
                      'وصول تقديري ~${provider.etaMinutes} دقيقة',
                ),
              if (provider.completedOrders > 0)
                _Chip(
                  icon: Icons.task_alt_rounded,
                  label: l10n?.sosPreviewCompleted('${provider.completedOrders}') ??
                      '${provider.completedOrders} طلب مكتمل',
                ),
            ],
          ),
          if (onCall != null && provider.phoneNumber != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton.icon(
                onPressed: onCall,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.call_rounded, size: 18, color: Colors.white),
                label: Text(
                  l10n?.sosCallProvider ?? 'اتصال بالمزوّد',
                  style: const TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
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

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurface
            : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.sosBlue),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

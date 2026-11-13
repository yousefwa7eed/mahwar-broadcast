import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../core/utils/distance_format.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة نداء نجدة بانتظار قرار المزوّد في الرئيسية — تفتح شاشة النداء
/// الرنّان (الاستلام/الرفض). لا تعرض الرقم قبل القبول.
class SosOfferCard extends StatelessWidget {
  const SosOfferCard({
    super.key,
    required this.order,
    required this.distanceMeters,
    required this.onOpen,
  });

  final Order order;
  final double? distanceMeters;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final distance = formatApproxDistance(
      distanceMeters,
      meterUnit: l10n?.m ?? 'م',
      kmUnit: l10n?.km ?? 'كم',
    );

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.orangePrimary, width: 1.4),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.emergency_share_rounded,
                  color: AppColors.orangePrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.sosIncomingTitle ?? 'نداء نجدة فوري',
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n?.sosIncomingCardSubtitle ??
                          'نداء نجدة — اقبل أو ارفض فوراً',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                distance,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppColors.orangePrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${order.carDisplayName}${order.carDetails.isEmpty ? '' : ' · ${order.carDetails}'}',
                  maxLines: 1,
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
              const SizedBox(width: 8),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: onOpen,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    l10n?.sosIncomingCardOpen ?? 'عرض النداء',
                    style: const TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/order.dart';
import '../../../../core/models/price_revision.dart';
import '../../../../l10n/app_localizations.dart';
import 'transaction_summary_card.dart';

/// مسار الطلب أثناء سريانه (قبل الحسم): نفس أحداث ملخّص المعاملة، لكن مع
/// الأحداث الجارية — تعديل السعر بعد الكشف وقرار العميل والمزوّد تظهر لحظة
/// وصولها عبر Realtime أو الاستطلاع، بلا انتظار إغلاق الطلب.
class OrderTimelineCard extends StatelessWidget {
  final Order order;

  /// سجل تعديل السعر لهذا الطلب إن وُجد — يُدرج أحداثه في مكانها الزمني.
  final PriceRevision? revision;

  /// لون مجال الخدمة — لا يغيّر منطق المسار، فقط هويته اللونية.
  final Color accent;

  const OrderTimelineCard({
    super.key,
    required this.order,
    this.revision,
    this.accent = AppColors.orangePrimary,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    final events = buildTransactionPath(order, l10n, revision: revision);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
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
              Icon(
                Icons.route_rounded,
                color: accent,
                size: 22,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n?.orderTimelineTitle ?? 'تتبّع الطلب',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final event in events) ...[
            TransactionEventTile(event: event),
            if (event != events.last) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

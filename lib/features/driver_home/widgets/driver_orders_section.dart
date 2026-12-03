import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/order_history_card.dart';
import '../../../l10n/app_localizations.dart';
import '../../provider_home/widgets/active_order_card.dart';
import '../driver_orders_data.dart';

/// قسم «طلباتك» في رئيسية السواق: الطلبات النشطة ببطاقة الطلب الكاملة
/// (نفس بطاقة المزوّد — عقد واحد يخدم الطرفين)، وآخر الطلبات المنتهية بصفوف
/// مختصرة. السواق لا يرى اسم المالك ولا هاتفه قبل تأكيد الطلب.
class DriverOrdersSection extends StatelessWidget {
  final DriverOrdersBundle bundle;
  final bool isDark;

  /// طلب أحداث تُعطّل زر الإتمام المرتبط.
  final bool completing;
  final void Function(DriverOrderItem item) onComplete;
  final void Function(DriverOrderItem item) onLocationTap;

  const DriverOrdersSection({
    super.key,
    required this.bundle,
    required this.isDark,
    required this.completing,
    required this.onComplete,
    required this.onLocationTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    if (bundle.active.isEmpty && bundle.recent.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Text(
          l10n?.driverOrdersEmpty ??
              'مفيش طلبات لسه — أول ما يوصلك طلب هيظهر هنا.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            height: 1.5,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          l10n?.driverOrdersActive ?? 'شغّالة الآن',
          primary,
          show: bundle.active.isNotEmpty,
        ),
        for (final item in bundle.active) ...[
          ActiveOrderCard(
            customerName: '',
            carMake: item.order.carMake,
            carModel: item.order.carModel,
            carYear: item.order.carYear,
            carColor: (item.order.carColor ?? '').trim().isEmpty
                ? null
                : item.order.carColor,
            carPlate: (item.order.carPlate ?? '').trim().isEmpty
                ? null
                : item.order.carPlate,
            issueType: item.serviceName,
            address: item.addressText ?? item.order.addressText ?? '',
            attachments: item.attachments,
            orderId: item.order.id,
            status: item.order.status,
            statusLabel: item.order.statusLabel(l10n),
            offeredPrice: item.order.offeredPrice,
            latitude: item.order.latitude == 0 ? null : item.order.latitude,
            longitude: item.order.longitude == 0
                ? null
                : item.order.longitude,
            createdAt: item.order.createdAt,
            onComplete: completing ? null : () => onComplete(item),
            onLocationTap: () => onLocationTap(item),
          ),
          const SizedBox(height: 12),
        ],
        _sectionTitle(
          l10n?.driverOrdersRecent ?? 'آخر الطلبات',
          primary,
          show: bundle.recent.isNotEmpty,
        ),
        if (bundle.recent.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              children: [
                for (var i = 0; i < bundle.recent.length; i++) ...[
                  OrderHistoryCard(
                    order: bundle.recent[i].order,
                    flat: true,
                    caption: bundle.recent[i].serviceName.isEmpty
                        ? null
                        : bundle.recent[i].serviceName,
                  ),
                  if (i != bundle.recent.length - 1)
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _sectionTitle(String text, Color color, {required bool show}) {
    if (!show) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

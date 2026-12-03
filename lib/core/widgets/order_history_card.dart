import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../models/order.dart';

/// بطاقة طلب في سجل المعاملات — ودجت عام ببيانات محقونة (بلا أي وصول لـ
/// Supabase) يصلح لسجلّي العميل والمزوّد معاً؛ سلوك النقر يقرره المستدعي.
///
/// سطران فقط داخل البطاقة: اسم المركبة، ثم الخدمة وتاريخها مع السعر في
/// الطرف — وأيقونة خدمة محايدة في البداية تمنح البطاقة مرساة بصرية، والحالة
/// في الطرف المقابل حتى لا تتنافس الأسطر على العرض الضيق.
class OrderHistoryCard extends StatelessWidget {
  final Order order;
  final VoidCallback? onTap;

  /// صف عارٍ داخل كارت مجمّع (تبويبات الرئيسية): بلا هامش أو ظل أو خلفية
  /// خاصة، فالسطح والفاصل بين الصفوف يملكهما الأب.
  final bool flat;

  /// إجراءات أسفل الصف (قبول/رفض/إتمام عند المزوّد) — خارج منطقة النقر
  /// حتى لا يلتقطها فتح التفاصيل.
  final Widget? footer;

  /// سطر توضيحي إضافي (مثل سبب الإلغاء في السجل) — لا يُرسم حين يكون فارغًا،
  /// فتبقى البطاقة في الرئيسية والطلبات النشطة على سطرين كما هي.
  final String? caption;

  const OrderHistoryCard({
    super.key,
    required this.order,
    this.onTap,
    this.flat = false,
    this.footer,
    this.caption,
  });

  static const double _radius = 18;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final statusColor = _statusColor(order.status);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final content = InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap?.call();
      },
      child: Padding(
        padding: flat
            ? const EdgeInsets.symmetric(horizontal: 16, vertical: 13)
            : const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
              children: [
                _ServiceTile(serviceTypeId: order.serviceTypeId, isDark: isDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        order.carDisplayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _subtitle(context, l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          color: secondary,
                        ),
                      ),
                      if (caption != null && caption!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            color: statusColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          order.statusLabel(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 19,
                      child: order.offeredPrice == null
                          ? null
                          : Text(
                              '${order.offeredPrice!.toStringAsFixed(0)} ${l10n?.egp ?? 'ج.م'}',
                              maxLines: 1,
                              style: const TextStyle(
                                fontFamily: 'Zain',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.orangePrimary,
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

    if (flat) {
      if (footer == null) return content;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          content,
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 13),
            child: footer,
          ),
        ],
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(_radius),
        clipBehavior: Clip.antiAlias,
        child: footer == null
            ? content
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  content,
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 14),
                    child: footer,
                  ),
                ],
              ),
      ),
    );
  }

  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppColors.warning;
      case OrderStatus.priced:
        return AppColors.orangePrimary;
      case OrderStatus.confirmed:
        return AppColors.success;
      case OrderStatus.awaitingCompletion:
        return AppColors.warning;
      case OrderStatus.rejectedByProvider:
      case OrderStatus.rejectedByOwner:
      case OrderStatus.cancelled:
        return AppColors.error;
      case OrderStatus.completed:
        return AppColors.success;
    }
  }

  String _subtitle(BuildContext context, AppLocalizations? l10n) {
    final service = _serviceTitle(l10n);
    final createdAt = order.createdAt;
    if (createdAt == null) return service;
    final day = MaterialLocalizations.of(
      context,
    ).formatShortDate(createdAt.toLocal());
    return '$service • $day';
  }

  /// اسم الخدمة بلغة العارض — المعرّفات هنا هي مفاتيح جدول service_types
  /// نفسه، فترجمة ARB تغنينا عن أي استعلام إضافي من داخل البطاقة.
  String _serviceTitle(AppLocalizations? l10n) {
    switch (order.serviceTypeId) {
      case 'crane':
        return l10n?.crane ?? 'ونش s.o.s';
      case 'tire':
        return l10n?.tire ?? 'خدمات الإطارات';
      case 'fuel':
        return l10n?.fuel ?? 'تزويد بنزين';
      case 'battery':
        return l10n?.battery ?? 'بطاريات/كهرباء';
      case 'mechanical':
        return l10n?.mechanical ?? 'ميكانيكي طوارئ';
      default:
        return '${l10n?.serviceLabel ?? 'خدمة:'} ${order.serviceTypeId}';
    }
  }
}

/// مربّع الأيقونة المحايد: مرساة بصرية للسطرين بلا إدخال لون ثالث في
/// البطاقة — لون الحالة وحده يحمل المعنى اللوني.
class _ServiceTile extends StatelessWidget {
  const _ServiceTile({required this.serviceTypeId, required this.isDark});

  final String serviceTypeId;
  final bool isDark;

  static IconData _iconFor(String serviceId) {
    switch (serviceId) {
      case 'crane':
        return Icons.fire_truck_rounded;
      case 'tire':
        return Icons.tire_repair_rounded;
      case 'fuel':
        return Icons.local_gas_station_rounded;
      case 'battery':
        return Icons.battery_charging_full_rounded;
      case 'mechanical':
        return Icons.build_rounded;
      default:
        return Icons.handyman_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : AppColors.lightBorder.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(
        _iconFor(serviceTypeId),
        size: 21,
        color: isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary,
      ),
    );
  }
}
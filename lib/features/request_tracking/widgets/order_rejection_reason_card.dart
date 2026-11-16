import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// سبب رفض العميل كما يراه المزوّد — بلا سبب مسجَّل لا يظهر شيء إطلاقًا.
///
/// يُقرأ من `get_order_rejection_reason` (ترجع الصفّ للمالك والمزوّد المشارك
/// وحدهما). الفشل صامت: بطاقة تفسيرية لا يجوز أن تُظهر خطأً أو تعطّل الشاشة.
class OrderRejectionReasonCard extends StatefulWidget {
  final String orderId;

  /// 'offer' لرفض عرض السعر الأول، 'revision' لرفض تعديل السعر بعد الكشف.
  final String kind;

  const OrderRejectionReasonCard({
    super.key,
    required this.orderId,
    this.kind = 'offer',
  });

  @override
  State<OrderRejectionReasonCard> createState() =>
      _OrderRejectionReasonCardState();
}

class _OrderRejectionReasonCardState extends State<OrderRejectionReasonCard> {
  String? _reasonCode;
  String _note = '';

  @override
  void initState() {
    super.initState();
    if (widget.orderId.isNotEmpty) _load();
  }

  Future<void> _load() async {
    try {
      final rows = await Supabase.instance.client.rpc(
        'get_order_rejection_reason',
        params: {'p_order_id': widget.orderId},
      );
      if (!mounted || rows is! List) return;
      for (final row in rows) {
        if (row is! Map) continue;
        if (row['kind'] != widget.kind) continue;
        setState(() {
          _reasonCode = row['reason_code'] as String?;
          _note = (row['note'] as String?)?.trim() ?? '';
        });
        return;
      }
    } catch (_) {
      // الدالة/الجدول قد لا يكونان منشورين بعد — لا شيء يُعرض.
    }
  }

  String _reasonLabel(AppLocalizations? l10n) {
    switch (_reasonCode) {
      case 'price_high':
        return l10n?.rejectReasonPriceHigh ?? 'السعر غالي';
      case 'ratings_low':
        return l10n?.rejectReasonRatingsLow ?? 'تقييمات المزوّد قليلة';
      case 'duration_long':
        return l10n?.rejectReasonDurationLong ?? 'المدة طويلة';
      case 'distance_far':
        return l10n?.rejectReasonDistanceFar ?? 'المسافة بعيدة';
      case 'other':
        return l10n?.rejectReasonOther ?? 'سبب آخر';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final label = _reasonLabel(l10n);

    if (label.isEmpty && _note.isEmpty) return const SizedBox.shrink();

    final details = <String>[
      if (label.isNotEmpty) label,
      if (_note.isNotEmpty) '«$_note»',
    ].join(' — ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.chat_bubble_outline_rounded,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.providerRejectionReason ?? 'سبب رفض العميل',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  details,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

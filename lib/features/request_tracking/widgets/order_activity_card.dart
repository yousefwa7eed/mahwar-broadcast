import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/order.dart';
import '../../../../core/models/order_event.dart';
import '../../../../l10n/app_localizations.dart';

/// بطاقة مختصرة تحكي «اللي بيحصل» جانب شريط المراحل: تعرض الأحداث المؤكدة
/// فقط (أُرسل الطلب، أُرسل التنبيه، اطّلع المزوّد، قدّم عرضاً، أكّد العميل…)
/// بتوقيت كل حدث.
///
/// خصوصية: حدث «الاطّلاع» لا يُعرض أبداً أثناء الانتظار (pending) — يظهر
/// فقط بعد رد المزوّد، حتى لا تتحوّل الشاشة إلى تتبّع حضور لحظي.
class OrderActivityCard extends StatelessWidget {
  final Order order;
  final List<OrderEvent> events;
  final Color accent;

  /// النسخة المدمجة داخل بطاقة الرئيسية: آخر ثلاثة أحداث فقط.
  final bool compact;

  const OrderActivityCard({
    super.key,
    required this.order,
    this.events = const [],
    this.accent = AppColors.orangePrimary,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final rows = _rows(l10n);
    final visible = compact && rows.length > 3
        ? rows.sublist(rows.length - 3)
        : rows;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 15, color: accent),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  l10n?.orderActivityTitle ?? 'آخر الأحداث',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < visible.length; i++) ...[
            _ActivityRow(
              label: visible[i].label,
              time: visible[i].time,
              accent: accent,
              isLast: i == visible.length - 1,
              muted: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            if (i != visible.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  List<_ActivityRowData> _rows(AppLocalizations? l10n) {
    final times = <String, DateTime?>{};
    for (final event in events) {
      times.putIfAbsent(event.event, () => event.createdAt);
    }

    final rows = <_ActivityRowData>[];
    final pending = order.status == OrderStatus.pending;

    rows.add(_ActivityRowData(
      l10n?.activitySent ?? 'أُرسل الطلب',
      order.createdAt,
    ));

    final notified = times['notified'];
    if (notified != null) {
      rows.add(_ActivityRowData(
        l10n?.activityNotified ?? 'أُرسل التنبيه للمزوّد',
        notified,
      ));
    }

    // الاطّلاع يُعرض بعد الرد فقط — لا أثر لحضور المزوّد أثناء الانتظار.
    if (!pending) {
      final viewed = times['viewed'];
      if (viewed != null) {
        rows.add(_ActivityRowData(
          l10n?.activityViewed ?? 'اطّلع المزوّد على الطلب',
          viewed,
        ));
      }
    }

    if (order.offeredPrice != null) {
      rows.add(_ActivityRowData(
        l10n?.activityPriced ?? 'قدّم المزوّد عرض سعر',
        times['priced'],
        accent: true,
      ));
    }

    switch (order.status) {
      case OrderStatus.pending:
        rows.add(_ActivityRowData(
          l10n?.activityWaiting ?? 'بانتظار رد المزوّد',
          null,
          waiting: true,
        ));
        break;
      case OrderStatus.priced:
        rows.add(_ActivityRowData(
          l10n?.activityAwaitingDecision ?? 'بانتظار قرارك على العرض',
          null,
          waiting: true,
        ));
        break;
      case OrderStatus.confirmed:
        rows.add(_ActivityRowData(
          l10n?.activityConfirmed ?? 'تم تأكيد العرض',
          times['confirmed'],
          accent: true,
        ));
        break;
      case OrderStatus.awaitingCompletion:
        rows.add(_ActivityRowData(
          l10n?.activityConfirmed ?? 'تم تأكيد العرض',
          times['confirmed'],
          accent: true,
        ));
        rows.add(_ActivityRowData(
          l10n?.activityCompletionRequested ??
              'أتمّ المزوّد الخدمة وطلب تأكيد الإغلاق',
          times['completion_requested'],
        ));
        rows.add(_ActivityRowData(
          l10n?.activityAwaitingClosure ?? 'بانتظار تأكيد الإغلاق',
          null,
          waiting: true,
        ));
        break;
      case OrderStatus.completed:
        rows.add(_ActivityRowData(
          l10n?.activityCompleted ?? 'تم إتمام الطلب',
          times['completed'],
          accent: true,
        ));
        break;
      case OrderStatus.rejectedByProvider:
        rows.add(_ActivityRowData(
          l10n?.activityRejectedProvider ?? 'انسحب المزوّد',
          times['rejected_provider'],
        ));
        break;
      case OrderStatus.rejectedByOwner:
        rows.add(_ActivityRowData(
          l10n?.activityRejectedOwner ?? 'رفضت العرض',
          times['rejected_owner'],
        ));
        break;
      case OrderStatus.cancelled:
        rows.add(_ActivityRowData(
          l10n?.activityCancelled ?? 'أُلغي الطلب',
          times['cancelled'],
        ));
        break;
    }

    return rows;
  }
}

class _ActivityRowData {
  final String label;
  final DateTime? time;
  final bool accent;
  final bool waiting;

  const _ActivityRowData(
    this.label,
    this.time, {
    this.accent = false,
    this.waiting = false,
  });
}

class _ActivityRow extends StatelessWidget {
  final String label;
  final DateTime? time;
  final Color accent;
  final bool isLast;
  final Color muted;

  const _ActivityRow({
    required this.label,
    required this.time,
    required this.accent,
    required this.isLast,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 3),
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isLast ? accent : muted.withValues(alpha: 0.45),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              height: 1.35,
              fontWeight: isLast ? FontWeight.bold : FontWeight.normal,
              color: isLast ? primary : muted,
            ),
          ),
        ),
        if (time != null) ...[
          const SizedBox(width: 6),
          Text(
            _clock(time!),
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 10.5,
              color: muted,
            ),
          ),
        ],
      ],
    );
  }

  /// توقيت محلي قصير بنمط «٤:٥٥ م».
  String _clock(DateTime time) {
    final local = time.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour < 12 ? 'ص' : 'م';
    return '$hour:$minute $period';
  }
}

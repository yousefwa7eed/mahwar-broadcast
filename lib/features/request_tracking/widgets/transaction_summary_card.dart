import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/avatar_config.dart';
import '../../../../core/models/order.dart';
import '../../../../core/models/price_revision.dart';
import '../../../../l10n/app_localizations.dart';

enum TransactionEventKind { neutral, accent, waiting, success, failure }

/// حدث في مسار المعاملة — عُنوان + توقيت (حين تتوفر منه بيانات دقيقة).
class TransactionEvent {
  final String label;
  final DateTime? time;
  final TransactionEventKind kind;

  const TransactionEvent(
    this.label, {
    this.time,
    this.kind = TransactionEventKind.neutral,
  });
}

/// يعيد مسار المعاملة كأحداث قابلة للعرض حسب الحالة الفعلية للطلب.
/// الخادم لا يخزّن سجل انتقالات، لكن المسار نفسه حتمي: إرسال ← (استلام
/// المزوّد) ← (عرض سعر) ← (تأكيد) ← (تعديل السعر بعد الكشف) ثم إتمام أو
/// فشل — والتوقيتات المتاحة (created_at / updated_at / decided_at) تُرفق
/// لكل حدث متاح منها بدقة.
List<TransactionEvent> buildTransactionPath(
  Order order,
  AppLocalizations? l10n, {
  PriceRevision? revision,
}) {
  final events = <TransactionEvent>[
    TransactionEvent(
      l10n?.transactionEventOrderSent ?? 'تم إرسال الطلب',
      time: order.createdAt,
    ),
  ];

  if (order.providerId != null) {
    events.add(TransactionEvent(
      l10n?.transactionEventProviderReceived ?? 'استلم المزوّد الطلب',
      kind: TransactionEventKind.accent,
    ));
  }

  final hasOffer = order.offeredPrice != null;
  if (hasOffer && order.status != OrderStatus.pending) {
    events.add(TransactionEvent(
      l10n?.transactionEventOfferWithPrice(
            order.offeredPrice!.toStringAsFixed(0),
            order.currency,
          ) ??
          'قدّم المزوّد عرض السعر (${order.offeredPrice!.toStringAsFixed(0)} ${order.currency})',
      kind: TransactionEventKind.accent,
    ));
  }

  if (order.status == OrderStatus.confirmed ||
      order.status == OrderStatus.completed) {
    events.add(TransactionEvent(
      l10n?.transactionEventOfferConfirmed ?? 'تم تأكيد العرض',
      kind: TransactionEventKind.accent,
    ));
  }

  if (revision != null) {
    events.addAll(_priceRevisionEvents(order, revision, l10n));
  }

  switch (order.status) {
    case OrderStatus.completed:
      events.add(TransactionEvent(
        l10n?.transactionEventCompleted ?? 'تم إتمام المعاملة',
        time: order.updatedAt,
        kind: TransactionEventKind.success,
      ));
      break;
    case OrderStatus.rejectedByProvider:
      // انسحاب المزوّد بعد رفض السعر الجديد مُوثّق في مسار المراجعة — لا
      // نكرّره كرفض عام بلا سياق.
      if (revision?.providerChoice != RevisionChoice.withdraw) {
        events.add(TransactionEvent(
          l10n?.transactionEventRejectedByProvider ?? 'رفض المزوّد المعاملة',
          time: order.updatedAt,
          kind: TransactionEventKind.failure,
        ));
      }
      break;
    case OrderStatus.rejectedByOwner:
      events.add(TransactionEvent(
        l10n?.transactionEventRejectedByOwner ?? 'رفض العميل عرض السعر',
        time: order.updatedAt,
        kind: TransactionEventKind.failure,
      ));
      break;
    case OrderStatus.cancelled:
      events.add(TransactionEvent(
        l10n?.transactionEventCancelledTimeout ??
            'أُلغي الطلب (انتهت مهلة الاستجابة)',
        time: order.updatedAt,
        kind: TransactionEventKind.failure,
      ));
      break;
    case OrderStatus.pending:
    case OrderStatus.priced:
    case OrderStatus.confirmed:
    // عرض الإغلاق يُسجَّل في شريط الأنشطة (أتمّ المزوّد ← بانتظار العميل).
    case OrderStatus.awaitingCompletion:
      break;
  }

  return events;
}

/// أحداث تعديل السعر بعد الكشف بالترتيب الزمني: الطلب ← قرار العميل (أو
/// انتهاء المهلة) ← قرار المزوّد عند الرفض. المراجعة واحدة لكل طلب، فالمسار
/// لا يتفرّع أكثر من هذا.
List<TransactionEvent> _priceRevisionEvents(
  Order order,
  PriceRevision revision,
  AppLocalizations? l10n,
) {
  final currency = order.currency;
  final oldPrice = revision.oldPrice.toStringAsFixed(0);
  final newPrice = revision.newPrice.toStringAsFixed(0);
  final events = <TransactionEvent>[
    TransactionEvent(
      l10n?.transactionEventPriceChangeRequested(oldPrice, newPrice, currency) ??
          'طلب المزوّد تعديل السعر بعد الكشف ($oldPrice ← $newPrice $currency)',
      time: revision.createdAt,
      kind: TransactionEventKind.accent,
    ),
  ];

  switch (revision.status) {
    case PriceRevisionStatus.pending:
      events.add(TransactionEvent(
        l10n?.transactionEventPriceChangeAwaitingOwner ??
            'بانتظار الرد على السعر الجديد',
        kind: TransactionEventKind.waiting,
      ));
      break;
    case PriceRevisionStatus.approved:
      events.add(TransactionEvent(
        l10n?.transactionEventPriceChangeApproved ??
            'تمت الموافقة على السعر الجديد',
        time: revision.decidedAt,
        kind: TransactionEventKind.success,
      ));
      break;
    case PriceRevisionStatus.rejected:
      events.add(TransactionEvent(
        revision.wasExpired
            ? (l10n?.transactionEventPriceChangeExpired ??
                'انتهت مهلة الرد — اعتُبر السعر الجديد مرفوضاً')
            : (l10n?.transactionEventPriceChangeRejected ?? 'رُفض السعر الجديد'),
        time: revision.decidedAt,
        kind: TransactionEventKind.failure,
      ));
      switch (revision.providerChoice) {
        case RevisionChoice.continueOriginal:
          events.add(TransactionEvent(
            l10n?.transactionEventPriceChangeContinued(oldPrice, currency) ??
                'قرّر المزوّد الإكمال بالسعر الأصلي ($oldPrice $currency)',
            kind: TransactionEventKind.accent,
          ));
          break;
        case RevisionChoice.withdraw:
          events.add(TransactionEvent(
            l10n?.transactionEventPriceChangeWithdrawn ??
                'انسحب المزوّد بعد رفض السعر الجديد',
            time: order.updatedAt,
            kind: TransactionEventKind.failure,
          ));
          break;
        default:
          events.add(TransactionEvent(
            l10n?.transactionEventPriceChangeAwaitingProvider ??
                'بانتظار قرار المزوّد: الإكمال بالسعر الأصلي أو الانسحاب',
            kind: TransactionEventKind.waiting,
          ));
      }
      break;
    case null:
      // حالة لا نفهمها: نعرض ما نعرفه (طلب التعديل) ولا نخمّن قراراً.
      break;
  }

  return events;
}

/// سبب فشل المعاملة + الجهة الرافضة — null إذا لم تفشل المعاملة.
String? transactionFailureReason(
  Order order,
  AppLocalizations? l10n, {
  PriceRevision? revision,
}) {
  switch (order.status) {
    case OrderStatus.rejectedByProvider:
      if (revision?.providerChoice == RevisionChoice.withdraw) {
        return l10n?.transactionFailureProviderWithdrawn ??
            'انسحاب المزوّد بعد رفض السعر الجديد';
      }
      return l10n?.transactionFailureProvider ?? 'رفض من جهة المزوّد';
    case OrderStatus.rejectedByOwner:
      return l10n?.transactionFailureOwner ?? 'رفض من جهة العميل';
    case OrderStatus.cancelled:
      return l10n?.transactionFailureAutoCancel ??
          'إلغاء تلقائي (انتهت مهلة الاستجابة)';
    case OrderStatus.completed:
    case OrderStatus.pending:
    case OrderStatus.priced:
    case OrderStatus.confirmed:
    case OrderStatus.awaitingCompletion:
      return null;
  }
}

/// بطاقة «ملخّص المعاملة» لأي طلب منتهٍ: تاريخ المعاملة، تاريخ الإنهاء،
/// اسم المزوّد، ومسار الأحداث التي مرّت عليها (الاكتمال أو الفشل مع
/// توضيح الجهة الرافضة).
class TransactionSummaryCard extends StatelessWidget {
  final Order order;
  final String providerName;
  final String workshopName;
  final String? avatarId;
  final String? avatarUrl;

  /// سجل تعديل السعر بعد الكشف — يُدرج أحداثه في المسار حين وُجد.
  final PriceRevision? revision;

  TransactionSummaryCard({
    super.key,
    required this.order,
    this.providerName = '',
    this.workshopName = '',
    this.avatarId,
    this.avatarUrl,
    this.revision,
  }) : assert(order.isFinalized, 'ملخّص المعاملة يُعرض للطلبات المنتهية فقط');

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final events = buildTransactionPath(order, l10n, revision: revision);
    final failureReason =
        transactionFailureReason(order, l10n, revision: revision);
    final providerLine = _providerLine();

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
              const Icon(Icons.receipt_long_rounded,
                  color: AppColors.orangePrimary, size: 22),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l10n?.transactionSummaryTitle ?? 'ملخّص المعاملة',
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
          _buildOutcome(context, isDark, failureReason),
          const SizedBox(height: 14),
          _buildInfoRow(
            context,
            isDark,
            icon: Icons.event_rounded,
            label: l10n?.transactionDateLabel ?? 'تاريخ المعاملة',
            value: _formatStamp(context, order.createdAt),
          ),
          if (order.updatedAt != null) ...[
            const SizedBox(height: 8),
            _buildInfoRow(
              context,
              isDark,
              icon: Icons.flag_rounded,
              label: l10n?.transactionClosedDateLabel ?? 'تاريخ الإنهاء',
              value: _formatStamp(context, order.updatedAt),
            ),
          ],
          if (providerLine != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AvatarWidget(
                  avatarId: avatarId,
                  role: 'provider',
                  size: 36,
                  photoUrl: avatarUrl,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildInfoRow(
                    context,
                    isDark,
                    icon: Icons.storefront_rounded,
                    label: l10n?.transactionProviderLabel ?? 'المزوّد',
                    value: providerLine,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Text(
            l10n?.transactionPathTitle ?? 'مسار المعاملة',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          for (final event in events) ...[
            TransactionEventTile(event: event),
            if (event != events.last) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  /// شارة النتيجة: خضراء «تمت المعاملة بنجاح» أو حمراء «لم تُنجز» مع
  /// توضيح الجهة الرافضة بشكل صريح.
  Widget _buildOutcome(
      BuildContext context, bool isDark, String? failureReason) {
    final l10n = AppLocalizations.of(context);
    final completed = order.status == OrderStatus.completed;
    final color = completed ? AppColors.success : AppColors.error;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(
            completed ? Icons.done_all_rounded : Icons.cancel_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  completed
                      ? (l10n?.transactionSucceeded ?? 'تمت المعاملة بنجاح')
                      : (l10n?.transactionFailed ?? 'لم تُنجز المعاملة'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                if (!completed && failureReason != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    failureReason,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: color,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _providerLine() {
    final name = (providerName.trim().isEmpty
            ? workshopName
            : providerName)
        .trim();
    if (name.isEmpty) return null;
    final workshop = workshopName.trim();
    if (workshop.isNotEmpty && workshop != name) {
      return '$name — $workshop';
    }
    return name;
  }

  Widget _buildInfoRow(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.orangePrimary),
        const SizedBox(width: 10),
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              color: textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
        ),
      ],
    );
  }

  String _formatStamp(BuildContext context, DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    final material = MaterialLocalizations.of(context);
    final day = material.formatMediumDate(local);
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return '$day • $time';
  }
}

/// صف حدث واحد في مسار المعاملة — أيقونة ملوّنة حسب النوع، عنوان، وتوقيت
/// إن توفر. مشترك بين «ملخّص المعاملة» و«تتبّع الطلب» حتى يبقى المسار متطابقاً
/// في الشاشتين.
class TransactionEventTile extends StatelessWidget {
  final TransactionEvent event;

  const TransactionEventTile({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = _eventColor(event.kind);
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(_eventIcon(event.kind), size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.label,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              if (event.time != null) ...[
                const SizedBox(height: 2),
                Text(
                  _formatStamp(context, event.time),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    color: textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Color _eventColor(TransactionEventKind kind) {
    switch (kind) {
      case TransactionEventKind.neutral:
        return AppColors.orangePrimary;
      case TransactionEventKind.accent:
        return AppColors.orangePrimary;
      case TransactionEventKind.waiting:
        return AppColors.warning;
      case TransactionEventKind.success:
        return AppColors.success;
      case TransactionEventKind.failure:
        return AppColors.error;
    }
  }

  IconData _eventIcon(TransactionEventKind kind) {
    switch (kind) {
      case TransactionEventKind.neutral:
        return Icons.send_rounded;
      case TransactionEventKind.accent:
        return Icons.price_check_rounded;
      case TransactionEventKind.waiting:
        return Icons.hourglass_empty_rounded;
      case TransactionEventKind.success:
        return Icons.check_circle_rounded;
      case TransactionEventKind.failure:
        return Icons.cancel_rounded;
    }
  }

  String _formatStamp(BuildContext context, DateTime? date) {
    if (date == null) return '—';
    final local = date.toLocal();
    final material = MaterialLocalizations.of(context);
    final day = material.formatMediumDate(local);
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return '$day • $time';
  }
}
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/price_revision.dart';
import '../../../core/services/server_clock.dart';
import '../../../core/widgets/attachments_gallery.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة تعديل السعر كما يراها العميل داخل شاشة تتبّع الطلب.
///
/// المراجعة معلّقة → عدّاد مهلة (ساعة الخادم لا ساعة الجهاز) + قرار الموافقة
/// أو الرفض. محسومة → نص الحالة فقط بلا أزرار. الزرّان يُمرَّران من الأب
/// (null يعني: لا قرار متاح — مزوّد يشاهد، أو طلب غير مؤكد).
class OwnerPriceRevisionCard extends StatelessWidget {
  final PriceRevision revision;
  final String currency;
  final bool isActing;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  const OwnerPriceRevisionCard({
    super.key,
    required this.revision,
    required this.currency,
    this.isActing = false,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.price_change_rounded,
                size: 20,
                color: AppColors.orangePrimary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n?.priceRevisionPendingTitle ??
                      'المزوّد طلب تعديل السعر',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n?.priceRevisionFromTo(
                  revision.oldPrice.toStringAsFixed(0),
                  revision.newPrice.toStringAsFixed(0),
                  currency,
                ) ??
                'من ${revision.oldPrice.toStringAsFixed(0)} $currency '
                    'إلى ${revision.newPrice.toStringAsFixed(0)} $currency',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.orangePrimary,
            ),
          ),
          if (revision.reason.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${l10n?.priceRevisionReasonLabel ?? 'السبب'}: ${revision.reason}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                color: textSecondary,
                height: 1.5,
              ),
            ),
          ],
          if (revision.attachments.isNotEmpty) ...[
            const SizedBox(height: 10),
            AttachmentsGallery(urls: revision.attachments, height: 70),
          ],
          ..._buildStatusSection(context, isDark, l10n, textSecondary),
        ],
      ),
    );
  }

  List<Widget> _buildStatusSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
    Color textSecondary,
  ) {
    if (revision.isPending) {
      final deadline = revision.respondDeadline;
      return [
        if (deadline != null) ...[
          const SizedBox(height: 12),
          _RevisionCountdown(deadline: deadline),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: isActing ? null : onApprove,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  l10n?.priceRevisionApprove ?? 'موافقة على السعر الجديد',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: isActing ? null : onReject,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  l10n?.priceRevisionReject ?? 'رفض السعر الجديد',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ];
    }

    final String hint;
    if (revision.isApproved) {
      hint = l10n?.priceRevisionApprovedHint ??
          'وافقت على السعر الجديد، والطلب مستمر.';
    } else if (revision.awaitsProviderDecision) {
      hint = l10n?.priceRevisionRejectedHint ??
          'رفضت السعر الجديد — المزوّد يختار بين الإكمال بالسعر الأصلي أو الانسحاب.';
    } else if (revision.providerChoice == 'continue') {
      hint = l10n?.priceRevisionContinued ?? 'المزوّد سيكمل بالسعر الأصلي.';
    } else {
      hint = l10n?.priceRevisionAwaitProvider ?? 'بانتظار قرار المزوّد.';
    }

    return [
      const SizedBox(height: 10),
      Text(
        hint,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 13,
          color: textSecondary,
          height: 1.5,
        ),
      ),
    ];
  }
}

/// عدّاد مهلة الرد (10 دقائق) — يُحسب ضد ساعة الخادم، ويختفي عند الصفر لأن
/// انتهاء المهلة يُسجَّل خادمياً (pg_cron) ويصل بالتحديث التالي.
class _RevisionCountdown extends StatefulWidget {
  final DateTime deadline;

  const _RevisionCountdown({required this.deadline});

  @override
  State<_RevisionCountdown> createState() => _RevisionCountdownState();
}

class _RevisionCountdownState extends State<_RevisionCountdown> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _computeRemaining();
    if (_remaining.inSeconds > 0) {
      _timer = Timer.periodic(
        const Duration(seconds: 1),
        (_) => _updateRemaining(),
      );
    }
    ServerClock.instance.refresh().then((_) {
      if (mounted) _updateRemaining();
    });
  }

  Duration _computeRemaining() {
    final next = widget.deadline.difference(ServerClock.instance.now);
    return next.inSeconds <= 0 ? Duration.zero : next;
  }

  void _updateRemaining() {
    final next = _computeRemaining();
    if (next.inSeconds <= 0) _timer?.cancel();
    if (mounted) setState(() => _remaining = next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_remaining.inSeconds <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
        ),
        child: Text(
          l10n?.priceRevisionExpiredHint ??
              'انتهت مهلة الرد — اعتُبر التعديل مرفوضاً وسيقرّر المزوّد.',
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            color: AppColors.error,
            height: 1.5,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_outlined, size: 18, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n?.priceRevisionTimeLeft(_fmt(_remaining)) ??
                  'مهلة الرد متبقية ${_fmt(_remaining)}',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.warning,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

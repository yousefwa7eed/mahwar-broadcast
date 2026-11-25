import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة طلب الانضمام المعلّق: اسم المؤسسة وخيار سحبه قبل الموافقة.
class DriverPendingCard extends StatefulWidget {
  final String orgName;
  final String? requestId;
  final bool isDark;

  /// تُستدعى بعد إلغاء الطلب حتى تعيد الشاشة جلب حالتها.
  final VoidCallback onCancelled;

  const DriverPendingCard({
    super.key,
    required this.orgName,
    required this.requestId,
    required this.isDark,
    required this.onCancelled,
  });

  @override
  State<DriverPendingCard> createState() => _DriverPendingCardState();
}

class _DriverPendingCardState extends State<DriverPendingCard> {
  bool _cancelling = false;

  Future<void> _cancel() async {
    final l10n = AppLocalizations.of(context);
    if (_cancelling) return;
    setState(() => _cancelling = true);
    try {
      await Supabase.instance.client.rpc(
        'cancel_join_request',
        params: {
          if (widget.requestId != null && widget.requestId!.isNotEmpty)
            'p_request_id': widget.requestId,
        },
      );
      if (!mounted) return;
      setState(() => _cancelling = false);
      AppMessenger.showToast(
        context,
        l10n?.driverJoinCancelled ?? 'تم إلغاء طلب الانضمام.',
      );
      widget.onCancelled();
    } catch (e) {
      if (!mounted) return;
      setState(() => _cancelling = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.notifPending.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.notifPending.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  color: AppColors.notifPending,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n?.driverJoinPendingTitle ?? 'طلبك تحت المراجعة',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Zain' : 'Poppins',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n?.driverJoinPendingBody(widget.orgName) ??
                'بانتظار موافقة ${widget.orgName}. سيصلك إشعار عند القبول.',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              height: 1.5,
              color: textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _cancelling ? null : _cancel,
            icon: _cancelling
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.close_rounded, size: 18),
            label: Text(l10n?.driverJoinCancel ?? 'إلغاء الطلب'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

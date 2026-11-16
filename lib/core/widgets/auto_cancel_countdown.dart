import 'dart:async';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../services/server_clock.dart';
import '../../l10n/app_localizations.dart';

/// مهلة رد المزوّد: رقم تنازلي + شريط تقدّم حتى إلغاء الطلب التلقائي.
///
/// مشتركة بين شاشة التتبع وبطاقة الطلب النشط في الرئيسية — نفس المهلة
/// ونفس الشكل في المكانين، فلا يظهر الطلب «معلّقاً» بلا حدّ واضح.
class AutoCancelCountdown extends StatefulWidget {
  final DateTime deadline;

  /// لحظة بداية المهلة (إنشاء الطلب) — تُستخدم لرسم شريط تقدّم لا لرقم فقط.
  final DateTime? startedAt;

  const AutoCancelCountdown({
    super.key,
    required this.deadline,
    this.startedAt,
  });

  @override
  State<AutoCancelCountdown> createState() => _AutoCancelCountdownState();
}

class _AutoCancelCountdownState extends State<AutoCancelCountdown> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    // ثبّت "الآن" على ساعة الخادم ثم احسب المتبقي — لا على ساعة الجهاز.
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
    if (next.inSeconds <= 0) {
      _timer?.cancel();
    }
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
    if (d.inHours > 0) {
      return '${d.inHours}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// نسبة الوقت المتبقي من إجمالي المهلة (1 = بدايتها، 0 = انتهت).
  double? get _fractionLeft {
    final start = widget.startedAt;
    if (start == null) return null;
    final total = widget.deadline.difference(start).inMilliseconds;
    if (total <= 0) return null;
    return (_remaining.inMilliseconds / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expired = _remaining.inSeconds <= 0;
    if (expired) return const SizedBox.shrink();

    final fraction = _fractionLeft;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n?.providerResponseWindowLabel ?? 'مهلة رد المزوّد',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.warning,
                  ),
                ),
              ),
              // الرقم وحده بخط العرض — يُقرأ في لمحة قبل انتهاء المهلة.
              Text(
                _fmt(_remaining),
                style: const TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.warning,
                ),
              ),
            ],
          ),
          if (fraction != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                color: AppColors.warning,
                backgroundColor: AppColors.warning.withValues(alpha: 0.20),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n?.autoCancelHint ?? 'سيُلغى الطلب تلقائياً عند انتهاء المهلة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                color: AppColors.warning.withValues(alpha: 0.85),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

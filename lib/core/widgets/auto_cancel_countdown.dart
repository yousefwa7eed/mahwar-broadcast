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

class _AutoCancelCountdownState extends State<AutoCancelCountdown>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late Duration _remaining;
  late final AnimationController _progress = AnimationController(vsync: this);
  Duration _total = Duration.zero;

  bool get _hasBar => widget.startedAt != null && _total > Duration.zero;

  @override
  void initState() {
    super.initState();
    // ثبّت "الآن" على ساعة الخادم ثم احسب المتبقي — لا على ساعة الجهاز.
    _remaining = _computeRemaining();
    _total = _computeTotal();
    _syncProgress();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = _computeRemaining();
      if (next.inSeconds <= 0) _timer?.cancel();
      if (mounted) setState(() => _remaining = next);
    });
    ServerClock.instance.refresh().then((_) {
      if (!mounted) return;
      _remaining = _computeRemaining();
      _total = _computeTotal();
      _syncProgress();
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(AutoCancelCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline ||
        oldWidget.startedAt != widget.startedAt) {
      _remaining = _computeRemaining();
      _total = _computeTotal();
      _syncProgress();
    }
  }

  Duration _computeRemaining() {
    final next = widget.deadline.difference(ServerClock.instance.now);
    return next.inSeconds <= 0 ? Duration.zero : next;
  }

  Duration _computeTotal() {
    final start = widget.startedAt;
    if (start == null) return Duration.zero;
    final total = widget.deadline.difference(start);
    return total.isNegative ? Duration.zero : total;
  }

  /// يرسم الشريط عند النسبة الحقيقية ثم يحرّكه خطيًا حتى الصفر — الحركة
  /// بإطار الرسم فتظل سلسة مهما كان طول المهلة.
  void _syncProgress() {
    _progress.stop();
    if (!_hasBar) {
      _progress.value = 0;
      return;
    }
    final fraction = (_remaining.inMilliseconds / _total.inMilliseconds)
        .clamp(0.0, 1.0);
    _progress.value = fraction;
    if (fraction > 0) {
      _progress.animateTo(
        0,
        duration: Duration(
          milliseconds: (fraction * _total.inMilliseconds).round(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final expired = _remaining.inSeconds <= 0;
    if (expired) return const SizedBox.shrink();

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
          if (_hasBar) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: AnimatedBuilder(
                animation: _progress,
                builder: (context, _) => LinearProgressIndicator(
                  value: _progress.value,
                  minHeight: 6,
                  color: AppColors.warning,
                  backgroundColor: AppColors.warning.withValues(alpha: 0.20),
                ),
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

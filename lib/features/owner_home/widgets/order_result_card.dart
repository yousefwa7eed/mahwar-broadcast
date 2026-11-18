import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/models/order.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة نتيجة المعاملة في الرئيسية: تظهر لحظة وصول الطلب لحالة نهائية
/// وتبقى خمس ثوانٍ بعدّ تنازلي بدل أن تختفي البطاقة فوراً — حتى يرى العميل
/// النتيجة (نجاح/فشل) بلون واضح، مع رابط لصفحة تفاصيل الطلب.
class OrderResultCard extends StatefulWidget {
  final Order order;
  final VoidCallback onFinished;
  final VoidCallback? onOpenDetails;

  const OrderResultCard({
    super.key,
    required this.order,
    required this.onFinished,
    this.onOpenDetails,
  });

  @override
  State<OrderResultCard> createState() => _OrderResultCardState();
}

class _OrderResultCardState extends State<OrderResultCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const int _seconds = 5;

  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: const Duration(seconds: _seconds),
  );

  Timer? _visibilityTimer;
  AppLifecycleState _lifecycle = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _countdown.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        widget.onFinished();
      }
    });
    // البطاقة تعيش داخل الرئيسية وقد تكون تحت شاشة أخرى أو التطبيق في
    // الخلفية — لا يبدأ العدّ ولا تُغلق البطاقة إلا حين يراها العميل فعلًا.
    _visibilityTimer = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _startWhenVisible(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _startWhenVisible());
  }

  void _startWhenVisible() {
    if (!mounted || _countdown.isAnimating || _countdown.isCompleted) return;
    final routeVisible = ModalRoute.of(context)?.isCurrent ?? true;
    if (!routeVisible || _lifecycle != AppLifecycleState.resumed) return;
    _visibilityTimer?.cancel();
    _visibilityTimer = null;
    _countdown.forward();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _visibilityTimer?.cancel();
    _countdown.dispose();
    super.dispose();
  }

  bool get _success => widget.order.status == OrderStatus.completed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final order = widget.order;
    final color = _success ? AppColors.success : AppColors.error;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDark ? 0.18 : 0.10),
              blurRadius: 20,
              spreadRadius: -6,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _success ? Icons.check_rounded : Icons.close_rounded,
                    color: color,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _title(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _subtitle(l10n),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          height: 1.4,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ملخص مختصر: العربية + المزوّد + السعر (إن وُجد).
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(Icons.directions_car_rounded, order.carDisplayName,
                    isDark),
                if (widget.order.offeredPrice != null)
                  _chip(
                    Icons.payments_rounded,
                    '${order.offeredPrice!.toStringAsFixed(0)} ${order.currency}',
                    isDark,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            AnimatedBuilder(
              animation: _countdown,
              builder: (context, _) {
                final remaining = (_seconds * (1 - _countdown.value))
                    .ceil()
                    .clamp(0, _seconds);
                return Row(
                  children: [
                    // دائرة مصمتة بلون النتيجة ورقم أبيض سميك فوقها — أوضح
                    // تباينًا من رقم ملوّن على خلفية البطاقة، والحلقة نفسها
                    // تسير بإطار الرسم فلا تقفز كل ثانية.
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: 0.32),
                            blurRadius: 12,
                            spreadRadius: -2,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 50,
                            height: 50,
                            child: CircularProgressIndicator(
                              value: 1 - _countdown.value,
                              strokeWidth: 3.5,
                              strokeCap: StrokeCap.round,
                              color: Colors.white.withValues(alpha: 0.9),
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.25,
                              ),
                            ),
                          ),
                          Text(
                            '$remaining',
                            style: const TextStyle(
                              fontFamily: 'Zain',
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              height: 1,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n?.orderResultClosesIn('$remaining') ??
                                'تُغلق هذه البطاقة بعد $remaining ثوانٍ',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              height: 1.4,
                              color: secondary,
                            ),
                          ),
                          if (widget.onOpenDetails != null) ...[
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 36,
                              child: FilledButton.icon(
                                onPressed: widget.onOpenDetails,
                                style: FilledButton.styleFrom(
                                  backgroundColor: color,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.receipt_long_rounded,
                                  size: 15,
                                ),
                                label: Text(
                                  l10n?.orderResultDetails ?? 'تفاصيل الطلب',
                                  style: const TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _title(AppLocalizations? l10n) {
    switch (widget.order.status) {
      case OrderStatus.completed:
        return l10n?.orderResultCompletedTitle ?? 'تم إتمام الطلب بنجاح';
      case OrderStatus.rejectedByProvider:
        return l10n?.orderResultProviderWithdrewTitle ??
            'انسحب المزوّد من الطلب';
      case OrderStatus.rejectedByOwner:
        return l10n?.orderResultRejectedTitle ?? 'رفضت عرض السعر';
      case OrderStatus.cancelled:
        return l10n?.orderResultCancelledTitle ?? 'تم إلغاء الطلب';
      default:
        return l10n?.orderResultEndedTitle ?? 'انتهى الطلب';
    }
  }

  String _subtitle(AppLocalizations? l10n) {
    if (_success) {
      return l10n?.orderResultCompletedBody ??
          'شكراً لاستخدامك محور — يمكنك تقييم المزوّد الآن.';
    }
    return l10n?.orderResultEndedBody ??
        'انتهت هذه المعاملة — يمكنك طلب مزوّد آخر في أي وقت.';
  }

  Widget _chip(IconData icon, String label, bool isDark) {
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: secondary),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              color: secondary,
            ),
          ),
        ],
      ),
    );
  }
}

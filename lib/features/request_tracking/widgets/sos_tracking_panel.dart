import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/avatar_config.dart';
import '../../../../core/models/order.dart';
import '../../../../core/widgets/verified_badge.dart';
import '../../../../l10n/app_localizations.dart';

/// لوحة متابعة نداء النجدة — الشكل المخصّص لصفحة تتبع نجدة فورية.
///
/// مسار الطلب العادي يدور حول سعر وعروض ومسار معاملة؛ نداء النجدة لا يمر
/// بأي منها: أُرسل ← قبله مزوّد ← وصل. لذا يُعرض هنا رأس أزرق بحالة مباشرة
/// وخطوات ثلاث، وبطاقة المزوّد بعد القبول فقط (رقمه لا يظهر قبل ذلك).
class SosTrackingPanel extends StatelessWidget {
  final Order order;
  final String providerName;
  final String workshopName;
  final String? avatarId;
  final String? avatarUrl;
  final VoidCallback? onCall;

  /// مرّ على تسجيل المزوّد يومان — تُعرض العلامة الزرقاء بجوار اسمه.
  final bool isVerified;

  const SosTrackingPanel({
    super.key,
    required this.order,
    this.providerName = '',
    this.workshopName = '',
    this.avatarId,
    this.avatarUrl,
    this.isVerified = false,
    this.onCall,
  });

  bool get _accepted => order.status == OrderStatus.confirmed;
  bool get _completed => order.status == OrderStatus.completed;
  bool get _failed =>
      order.status == OrderStatus.rejectedByProvider ||
      order.status == OrderStatus.rejectedByOwner ||
      order.status == OrderStatus.cancelled;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final headline = _headline(l10n);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: AppColors.sosBlueGradient,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: AppColors.sosBlue.withValues(
                  alpha: isDark ? 0.30 : 0.22,
                ),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _LivePill(
                    label: _failed
                        ? (l10n?.sosTrackingEnded ?? 'انتهى')
                        : _completed
                        ? (l10n?.sosTrackingDone ?? 'مكتمل')
                        : (l10n?.sosTrackingLive ?? 'مباشر'),
                    live: !_failed && !_completed,
                  ),
                  const Spacer(),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(headline.$3, size: 22, color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                headline.$1,
                style: const TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                headline.$2,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  height: 1.5,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 18),
              SosSteps(
                accepted: _accepted || _completed,
                completed: _completed,
                failed: _failed,
              ),
            ],
          ),
        ),
        if (_accepted) ...[
          const SizedBox(height: 12),
          _ProviderRow(
            providerName: providerName,
            workshopName: workshopName,
            avatarId: avatarId,
            avatarUrl: avatarUrl,
            etaMinutes: order.etaMinutes,
            onCall: onCall,
            isVerified: isVerified,
            isDark: isDark,
            l10n: l10n,
          ),
        ],
      ],
    );
  }

  (String, String, IconData) _headline(AppLocalizations? l10n) {
    switch (order.status) {
      case OrderStatus.pending:
        final sent = (order.providerId ?? '').isNotEmpty;
        return sent
            ? (
                l10n?.sosTrackingSentTitle ?? 'النداء عند مزوّد نجدة',
                l10n?.sosTrackingSentBody ??
                    'بانتظار ردّه الآن. لو لم يرد ينتقل النداء تلقائياً لمزوّد آخر.',
                Icons.local_shipping_rounded,
              )
            : (
                l10n?.sosTrackingSearchingTitle ?? 'جارٍ البحث عن مزوّد نجدة',
                l10n?.sosTrackingSearchingBody ??
                    'نوزّع النداء على أقرب مزوّد متاح، ونحدّث هذه الصفحة فور ردّه.',
                Icons.local_shipping_rounded,
              );
      // لا سعر في نداء النجدة، لكن تُعامَل priced كقبول احتياطاً.
      case OrderStatus.priced:
      case OrderStatus.confirmed:
        return (
          l10n?.sosTrackingOnWayTitle ?? 'المزوّد في طريقه إليك',
          l10n?.sosTrackingOnWayBody ??
              'موقعك يُشارك مع المزوّد أثناء الطريق، ويمكنك الاتصال به من هنا.',
          Icons.local_shipping_rounded,
        );
      case OrderStatus.awaitingCompletion:
        return (
          l10n?.orderStatusAwaitingCompletion ?? 'بانتظار تأكيد الإغلاق',
          l10n?.orderAwaitingCompletionSub ??
              'المزوّد أتمّ الخدمة — الطلب بيتقفل بعد تأكيد الإغلاق.',
          Icons.hourglass_top_rounded,
        );
      case OrderStatus.completed:
        return (
          l10n?.sosTrackingCompletedTitle ?? 'تم إتمام نداء النجدة',
          l10n?.sosTrackingCompletedBody ??
              'نتمنى أن تكون بخير. يمكنك تقييم تجربتك مع المزوّد من صفحة الطلب.',
          Icons.task_alt_rounded,
        );
      case OrderStatus.rejectedByProvider:
        return (
          l10n?.sosTrackingWithdrawnTitle ?? 'انسحب المزوّد من النداء',
          l10n?.sosTrackingWithdrawnBody ??
              'اعتذر المزوّد بعد قبول النداء. أرسل نداءً جديداً أو تواصل بأرقام الأوناش المسجّلة.',
          Icons.person_off_rounded,
        );
      case OrderStatus.rejectedByOwner:
      case OrderStatus.cancelled:
        return (
          l10n?.sosTrackingCancelledTitle ?? 'تم إلغاء النداء',
          l10n?.sosTrackingCancelledBody ??
              'لا يوجد مزوّد نشط على هذا النداء الآن.',
          Icons.cancel_rounded,
        );
    }
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill({required this.label, required this.live});

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: live
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.55),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// خطوات نداء النجدة الثلاث (إرسال ← قبول ← إتمام).
///
/// تُستخدم داخل الرأس الأزرق في لوحة المتابعة، وعلى سطح عادي في بطاقة
/// الرئيسية ([onGradient] = false) فتتبدّل الألوان من الأبيض إلى الأزرق.
class SosSteps extends StatelessWidget {
  const SosSteps({
    super.key,
    required this.accepted,
    required this.completed,
    required this.failed,
    this.onGradient = true,
  });

  final bool accepted;
  final bool completed;
  final bool failed;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _Step(
            icon: Icons.send_rounded,
            label: l10n?.sosTrackingStepSent ?? 'إرسال النداء',
            state: _StepState.done,
            onGradient: onGradient,
          ),
        ),
        Expanded(
          child: _Step(
            icon: accepted ? Icons.check_rounded : Icons.verified_rounded,
            label: l10n?.sosTrackingStepAccepted ?? 'قبول المزوّد',
            state: accepted
                ? _StepState.done
                : failed
                ? _StepState.failed
                : _StepState.active,
            onGradient: onGradient,
          ),
        ),
        Expanded(
          child: _Step(
            icon: completed ? Icons.check_rounded : Icons.flag_rounded,
            label: l10n?.sosTrackingStepDone ?? 'إتمام الخدمة',
            state: completed
                ? _StepState.done
                : failed
                ? _StepState.failed
                : _StepState.pending,
            onGradient: onGradient,
          ),
        ),
      ],
    );
  }
}

enum _StepState { done, active, pending, failed }

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.label,
    required this.state,
    this.onGradient = true,
  });

  final IconData icon;
  final String label;
  final _StepState state;
  final bool onGradient;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final done = state == _StepState.done;
    final failed = state == _StepState.failed;
    final active = state == _StepState.active;

    final Color circleColor;
    final Color iconColor;
    final Color labelColor;
    Border? border;

    if (onGradient) {
      circleColor = done
          ? Colors.white
          : Colors.white.withValues(alpha: failed ? 0.30 : 0.12);
      iconColor = done
          ? AppColors.sosBlueDark
          : Colors.white.withValues(alpha: failed ? 0.85 : 0.7);
      labelColor = Colors.white.withValues(
        alpha: done || active ? 0.95 : 0.65,
      );
      if (active) {
        border = Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.5,
        );
      }
    } else {
      final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
      final primary =
          isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
      final secondary =
          isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
      circleColor = done
          ? AppColors.sosBlue
          : failed
          ? AppColors.error.withValues(alpha: 0.14)
          : active
          ? AppColors.sosBlue.withValues(alpha: 0.14)
          : surface;
      iconColor = done
          ? Colors.white
          : failed
          ? AppColors.error
          : active
          ? AppColors.sosBlue
          : secondary;
      labelColor = failed
          ? AppColors.error
          : (done || active ? primary : secondary);
      if (active) {
        border = Border.all(color: AppColors.sosBlue, width: 1.5);
      }
    }

    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: border,
          ),
          child: Icon(icon, size: 15, color: iconColor),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11,
            fontWeight: done || active ? FontWeight.bold : FontWeight.normal,
            color: labelColor,
          ),
        ),
      ],
    );
  }
}

class _ProviderRow extends StatelessWidget {
  const _ProviderRow({
    required this.providerName,
    required this.workshopName,
    required this.avatarId,
    required this.avatarUrl,
    required this.etaMinutes,
    required this.onCall,
    required this.isVerified,
    required this.isDark,
    required this.l10n,
  });

  final String providerName;
  final String workshopName;
  final String? avatarId;
  final String? avatarUrl;
  final int? etaMinutes;
  final VoidCallback? onCall;
  final bool isVerified;
  final bool isDark;
  final AppLocalizations? l10n;

  @override
  Widget build(BuildContext context) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final workshop = workshopName.trim();
    final title = workshop.isEmpty
        ? (providerName.trim().isEmpty
              ? (l10n?.sosProviderFallbackName ?? 'مزوّد النجدة')
              : providerName.trim())
        : workshop;
    final fullName = providerName.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          AvatarWidget(
            avatarId: avatarId,
            photoUrl: avatarUrl,
            role: 'provider',
            size: 46,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.sosTrackingProviderLabel ?? 'مزوّد النجدة',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Zain',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 5),
                      const VerifiedBadge(size: 16),
                    ],
                  ],
                ),
                if (fullName.isNotEmpty && fullName != title) ...[
                  const SizedBox(height: 1),
                  Text(
                    fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: secondary,
                    ),
                  ),
                ],
                if (etaMinutes != null && etaMinutes! > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    l10n?.sosEta('$etaMinutes') ??
                        'يصل خلال ~$etaMinutes دقيقة',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onCall != null) ...[
            const SizedBox(width: 8),
            Material(
              color: AppColors.success.withValues(alpha: 0.10),
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: onCall,
                tooltip: l10n?.sosCallProvider ?? 'اتصال بالمزوّد',
                icon: const Icon(
                  Icons.call_rounded,
                  size: 20,
                  color: AppColors.success,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

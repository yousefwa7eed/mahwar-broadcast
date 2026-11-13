import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/location_gate_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utils/provider_silence.dart';
import '../../../l10n/app_localizations.dart';

/// بانر المزوّد أثناء الطلب المؤكَّد: موقعُه هو ما يراه العميل، وإذا توقّف
/// إرساله فلن يستطيع إتمام الطلب أصلًا (الخادم يرفض موقعاً أقدم من 5 دقائق).
/// يظهر هذا البانر داخل التطبيق فقط — أما والتطبيق مغلق فلا يصل إلا إشعار
/// الدفع من مراقب الصمت على الخادم.
///
/// ثلاث حالات:
///  * خدمة الموقع/الإذن مقفول → «خدمة الموقع متوقفة» + زر تفعيل.
///  * إرسال بدأ ولم يصل شيء بعد، أو آخر إرسال أقدم من 5 دقائق → عدد الدقائق.
///  * غير ذلك → لا يُرسم شيء.
class ProviderLocationAlertCard extends StatefulWidget {
  final ValueListenable<DateTime?> lastSentAt;
  final ValueListenable<bool> blocked;
  final ValueListenable<bool> sharing;

  const ProviderLocationAlertCard({
    super.key,
    required this.lastSentAt,
    required this.blocked,
    required this.sharing,
  });

  @override
  State<ProviderLocationAlertCard> createState() =>
      _ProviderLocationAlertCardState();
}

class _ProviderLocationAlertCardState extends State<ProviderLocationAlertCard> {
  Timer? _ticker;
  bool _enabling = false;

  @override
  void initState() {
    super.initState();
    widget.lastSentAt.addListener(_refresh);
    widget.blocked.addListener(_refresh);
    widget.sharing.addListener(_refresh);
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void didUpdateWidget(ProviderLocationAlertCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lastSentAt != widget.lastSentAt) {
      oldWidget.lastSentAt.removeListener(_refresh);
      widget.lastSentAt.addListener(_refresh);
    }
    if (oldWidget.blocked != widget.blocked) {
      oldWidget.blocked.removeListener(_refresh);
      widget.blocked.addListener(_refresh);
    }
    if (oldWidget.sharing != widget.sharing) {
      oldWidget.sharing.removeListener(_refresh);
      widget.sharing.addListener(_refresh);
    }
  }

  @override
  void dispose() {
    widget.lastSentAt.removeListener(_refresh);
    widget.blocked.removeListener(_refresh);
    widget.sharing.removeListener(_refresh);
    _ticker?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// طلب الموقع الآن (يطلب الإذن إن لزم) ثم تحديث البوابة. لو بقيت الخدمة
  /// مقفولة نفتح إعدادات الموقع في النظام.
  Future<void> _enable() async {
    if (_enabling) return;
    setState(() => _enabling = true);
    try {
      final position = await LocationService.instance.getCurrentPosition(
        forceRefresh: true,
      );
      final status = await LocationGateService.instance.refresh();
      if (position == null &&
          status == LocationGateStatus.serviceOff &&
          mounted) {
        await Geolocator.openLocationSettings();
      }
    } catch (_) {
      // لا شيء إضافي — الحالة تُعاد قراءتها في الإطار القادم.
    } finally {
      if (mounted) setState(() => _enabling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.sharing.value) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final blocked = widget.blocked.value;
    final lastSentAt = widget.lastSentAt.value;
    final minutes = ProviderSilence.since(lastLocationAt: lastSentAt).inMinutes;
    final stale =
        lastSentAt == null || minutes >= ProviderSilence.firstNudge.inMinutes;

    if (!blocked && !stale) return const SizedBox.shrink();

    final message = blocked
        ? (l10n?.providerLocationBannerOff ??
            'خدمة الموقع متوقفة — لن تتمكّن من إتمام الطلب قبل تفعيلها.')
        : lastSentAt == null
        ? (l10n?.providerLocationBannerNoSignal ??
            'لم نستلم موقعك بعد — لن تتمكّن من إتمام الطلب قبل إرساله.')
        : (l10n?.providerLocationBannerStale(minutes) ??
            'آخر تحديث لموقعك منذ $minutes دقيقة — لن تتمكّن من إتمام الطلب قبل تحديثه.');

    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_off_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.5,
                    color: secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: _enabling ? null : _enable,
              icon: _enabling
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.orangePrimary,
                      ),
                    )
                  : const Icon(
                      Icons.my_location_rounded,
                      size: 16,
                      color: AppColors.orangePrimary,
                    ),
              label: Text(
                l10n?.providerLocationBannerAction ?? 'تفعيل الموقع',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.orangePrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

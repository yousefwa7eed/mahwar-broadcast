import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../../provider_home/widgets/availability_toggle.dart';
import '../driver_home_data.dart';
import 'driver_identity_qr.dart';

/// بطاقة حالة العضوية: المؤسسة، الوحدة، أوضاع التوزيع والتسعير، التوفّر،
/// هوية السائق QR، ومغادرة المؤسسة.
class DriverOrgCard extends StatefulWidget {
  final DriverHomeData data;
  final String? driverId;
  final bool isDark;
  final bool isOnline;
  final bool togglingOnline;
  final ValueChanged<bool> onToggleOnline;

  /// تُستدعى بعد مغادرة المؤسسة حتى تنتقل الشاشة لحالة «بلا مؤسسة».
  final VoidCallback onLeftOrg;

  const DriverOrgCard({
    super.key,
    required this.data,
    required this.driverId,
    required this.isDark,
    required this.isOnline,
    required this.togglingOnline,
    required this.onToggleOnline,
    required this.onLeftOrg,
  });

  @override
  State<DriverOrgCard> createState() => _DriverOrgCardState();
}

class _DriverOrgCardState extends State<DriverOrgCard> {
  bool _leaving = false;

  Future<void> _leaveOrg() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.driverLeaveConfirmTitle ?? 'مغادرة المؤسسة',
      message:
          l10n?.driverLeaveConfirmBody ??
          'سيتم إخلاء وحدتك من المؤسسة، وتحتاج لطلب انضمام جديد للعودة.',
      confirmLabel: l10n?.driverLeaveOrg ?? 'مغادرة المؤسسة',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _leaving = true);
    try {
      await Supabase.instance.client.rpc('leave_org');
      if (!mounted) return;
      setState(() => _leaving = false);
      AppMessenger.showToast(
        context,
        l10n?.driverLeaveDone ?? 'تمت مغادرة المؤسسة.',
      );
      widget.onLeftOrg();
    } catch (e) {
      if (!mounted) return;
      setState(() => _leaving = false);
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
    final org = widget.data.org!;
    final unit = widget.data.unit!;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      children: [
        _SectionCard(
          isDark: isDark,
          children: [
            _Header(
              icon: Icons.business_rounded,
              title: l10n?.driverOrgSectionTitle ?? 'مؤسستك',
              isArabic: isArabic,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              org.workshopName,
              style: TextStyle(
                fontFamily: isArabic ? 'Zain' : 'Poppins',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            if ((org.address ?? '').isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                org.address!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  color: textSecondary,
                ),
              ),
            ],
            if ((org.phoneNumber ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.call_outlined, size: 15, color: textSecondary),
                  const SizedBox(width: 6),
                  Text(
                    '${l10n?.driverOrgPhoneLabel ?? 'هاتف المؤسسة'}: ${org.phoneNumber}',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ModeChip(
                  icon: org.isManualDispatch
                      ? Icons.assignment_ind_rounded
                      : Icons.campaign_rounded,
                  label: org.isManualDispatch
                      ? (l10n?.driverDispatchManual ??
                          'المؤسسة توزّع الطلبات على السواقين')
                      : (l10n?.driverDispatchBroadcast ??
                          'الطلبات تظهر لكل سواق المؤسسة'),
                ),
                _ModeChip(
                  icon: org.isOrgPricing
                      ? Icons.storefront_rounded
                      : Icons.sell_rounded,
                  label: org.isOrgPricing
                      ? (l10n?.driverPricingByOrg ?? 'السعر تحدده المؤسسة')
                      : (l10n?.driverPricingByDriver ?? 'أنت من يحدد السعر'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SectionCard(
          isDark: isDark,
          children: [
            _Header(
              icon: Icons.local_shipping_rounded,
              title: l10n?.driverUnitSectionTitle ?? 'وحدتك',
              isArabic: isArabic,
              textSecondary: textSecondary,
            ),
            const SizedBox(height: 10),
            Text(
              (unit.label ?? '').trim().isNotEmpty
                  ? unit.label!
                  : (l10n?.driverUnitSectionTitle ?? 'وحدتك'),
              style: TextStyle(
                fontFamily: isArabic ? 'Zain' : 'Poppins',
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              unit.vehicleLabel ?? (l10n?.driverUnitNoVehicle ?? 'لم تُحدد مركبة للوحدة.'),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            if (unit.isActive)
              AvailabilityToggle(
                isOnline: widget.isOnline,
                onToggle: widget.togglingOnline ? (_) {} : widget.onToggleOnline,
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.notifPending.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.notifPending.withValues(alpha: 0.30),
                  ),
                ),
                child: Text(
                  l10n?.driverUnitPaused ??
                      'وحدتك موقوفة حاليًا من المؤسسة. تواصل معها لإعادة تفعيلها.',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.notifPending,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        // لا QR بمعرّف المؤسسة أبداً: كود هوية السائق يُعرض فقط حين نعرف
        // معرّف المستخدم الحقيقي، وإلا يختفي كامل البطاقة بدل ترميز هوية خطأ.
        if (widget.driverId != null)
          DriverIdentityQr(driverId: widget.driverId!, isDark: isDark),
        const SizedBox(height: 18),
        TextButton.icon(
          onPressed: _leaving ? null : _leaveOrg,
          icon: _leaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.logout_rounded, size: 18),
          label: Text(l10n?.driverLeaveOrg ?? 'مغادرة المؤسسة'),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final bool isDark;
  final List<Widget> children;

  const _SectionCard({required this.isDark, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isArabic;
  final Color textSecondary;

  const _Header({
    required this.icon,
    required this.title,
    required this.isArabic,
    required this.textSecondary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: textSecondary),
        const SizedBox(width: 6),
        Text(
          title,
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _ModeChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.orangePrimary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';

/// قسم طلبات الانضمام داخل صفحة «ورشتي»: قبول (على وحدة شاغرة أو وحدة جديدة)
/// أو رفض — كله داخل `decide_org_join_request`.
class OrgRequestsSection extends StatelessWidget {
  final List<OrgJoinRequest> requests;
  final List<OrgUnit> units;
  final bool isDark;
  final VoidCallback onChanged;

  const OrgRequestsSection({
    super.key,
    required this.requests,
    required this.units,
    required this.isDark,
    required this.onChanged,
  });

  Future<void> _approve(BuildContext context, OrgJoinRequest request) async {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final vacant = units.where((u) => u.isVacant).toList(growable: false);

    final unitId = await showModalBottomSheet<_UnitChoice>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.add_circle_outline_rounded,
                color: AppColors.orangePrimary,
              ),
              title: Text(
                l10n?.orgUnitAddTitle ?? 'وحدة جديدة',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: () =>
                  Navigator.of(sheetContext).pop(const _UnitChoice(null)),
            ),
            for (final unit in vacant)
              ListTile(
                leading: const Icon(Icons.local_shipping_outlined),
                title: Text(
                  (unit.label ?? '').trim().isNotEmpty
                      ? unit.label!
                      : (l10n?.orgUnitVacant ?? 'وحدة شاغرة'),
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  ),
                ),
                subtitle: unit.vehicleLabel == null
                    ? null
                    : Text(
                        unit.vehicleLabel!,
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                        ),
                      ),
                onTap: () =>
                    Navigator.of(sheetContext).pop(_UnitChoice(unit.id)),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (unitId == null || !context.mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'decide_org_join_request',
        params: {
          'p_request_id': request.id,
          'p_approve': true,
          'p_unit_id': unitId.unitId,
        },
      );
      if (!context.mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.orgRequestApproved ?? 'تم قبول الطلب وإنشاء وحدة للسائق.',
      );
      onChanged();
    } catch (e) {
      if (!context.mounted) return;
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  Future<void> _reject(BuildContext context, OrgJoinRequest request) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.orgRequestReject ?? 'رفض',
      message:
          '${request.driverName ?? ''} — ${l10n?.orgRequestReject ?? 'رفض'}؟',
      confirmLabel: l10n?.orgRequestReject ?? 'رفض',
      confirmColor: AppColors.error,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await Supabase.instance.client.rpc(
        'decide_org_join_request',
        params: {
          'p_request_id': request.id,
          'p_approve': false,
        },
      );
      if (!context.mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.orgRequestRejected ?? 'تم رفض الطلب.',
      );
      onChanged();
    } catch (e) {
      if (!context.mounted) return;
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
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OrgSectionHeader(
          icon: Icons.person_add_alt_1_outlined,
          title: requests.isEmpty
              ? (l10n?.orgRequestsTab ?? 'طلبات الانضمام')
              : '${l10n?.orgRequestsTab ?? 'طلبات الانضمام'} (${requests.length})',
        ),
        const SizedBox(height: 8),
        if (requests.isEmpty)
          OrgSectionCard(
            isDark: isDark,
            children: [
              Text(
                l10n?.orgNoRequests ?? 'لا توجد طلبات انضمام معلّقة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  color: textSecondary,
                ),
              ),
            ],
          )
        else
          for (final request in requests) ...[
            OrgSectionCard(
              isDark: isDark,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.person_add_alt_1_rounded,
                      size: 20,
                      color: AppColors.orangePrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            request.driverName ?? '—',
                            style: TextStyle(
                              fontFamily: isArabic ? 'Zain' : 'Poppins',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            ),
                          ),
                          if ((request.driverPhone ?? '').isNotEmpty)
                            Text(
                              request.driverPhone!,
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12.5,
                                color: textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () => _approve(context, request),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.success,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l10n?.orgRequestApprove ?? 'قبول',
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _reject(context, request),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.5),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          l10n?.orgRequestReject ?? 'رفض',
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _UnitChoice {
  final String? unitId;

  const _UnitChoice(this.unitId);
}

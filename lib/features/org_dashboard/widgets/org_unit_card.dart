import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/service_type_directory.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';
import 'org_unit_editor_sheet.dart';
import 'unit_analytics_sheet.dart';

/// بطاقة وحدة في لوحة المؤسسة: المركبة، السائق، الحالة، التخصصات، وأفعال
/// التعديل/الإيقاف/إزالة السائق/الحذف (كلها عبر RPCs مغلقة).
class OrgUnitCard extends StatefulWidget {
  final OrgUnit unit;
  final MyOrg org;
  final bool isDark;

  /// صاحب الحساب — لا نعرض «إزالة السائق» لسائق الوحدة إن كان هو المزوّد
  /// نفسه (المؤسسة الفردية)، والخادم يرفضها أيضًا بـ CANNOT_REMOVE_OWNER.
  final String? viewerId;

  final VoidCallback onChanged;

  const OrgUnitCard({
    super.key,
    required this.unit,
    required this.org,
    required this.isDark,
    required this.viewerId,
    required this.onChanged,
  });

  @override
  State<OrgUnitCard> createState() => _OrgUnitCardState();
}

class _OrgUnitCardState extends State<OrgUnitCard> {
  bool _busy = false;

  Future<void> _run(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      setState(() => _busy = false);
      if (successMessage != null) {
        AppMessenger.showToast(context, successMessage);
      }
      widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppMessenger.showToast(
        context,
        RpcErrorTranslator.translate(e, l10n),
        background: AppColors.error,
      );
    }
  }

  Future<void> _toggleStatus() async {
    final unit = widget.unit;
    final next = unit.isActive ? 'paused' : 'active';
    await _run(
      () => Supabase.instance.client.rpc(
        'update_org_unit',
        params: {'p_unit_id': unit.id, 'p_status': next},
      ),
    );
  }

  Future<void> _removeDriver() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.orgUnitRemoveDriver ?? 'إزالة السائق',
      message:
          l10n?.orgUnitRemoveDriverConfirm ??
          'سيخرج السائق من الوحدة دون حذفها. متابعة؟',
      confirmLabel: l10n?.orgUnitRemoveDriver ?? 'إزالة السائق',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => Supabase.instance.client.rpc(
        'remove_unit_driver',
        params: {'p_unit_id': widget.unit.id},
      ),
      successMessage: l10n?.orgUnitDriverRemoved ?? 'تمت إزالة السائق.',
    );
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.orgUnitDelete ?? 'حذف الوحدة',
      message:
          l10n?.orgUnitDeleteConfirm ??
          'سيتم حذف الوحدة نهائيًا. هل أنت متأكد؟',
      confirmLabel: l10n?.orgUnitDelete ?? 'حذف الوحدة',
      confirmColor: AppColors.error,
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => Supabase.instance.client.rpc(
        'delete_org_unit',
        params: {'p_unit_id': widget.unit.id},
      ),
      successMessage: l10n?.orgUnitDeleted ?? 'تم حذف الوحدة.',
    );
  }

  Future<void> _edit() async {
    final saved = await showOrgUnitEditorSheet(
      context,
      org: widget.org,
      unit: widget.unit,
    );
    if (saved && mounted) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final unit = widget.unit;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final canRemoveDriver =
        unit.hasDriver && unit.driverId != widget.viewerId;

    return OrgSectionCard(
      isDark: isDark,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (unit.label ?? '').trim().isNotEmpty
                        ? unit.label!
                        : (l10n?.orgUnitVacant ?? 'وحدة شاغرة'),
                    style: TextStyle(
                      fontFamily: isArabic ? 'Zain' : 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    unit.vehicleLabel ??
                        (l10n?.driverUnitNoVehicle ??
                            'لم تُحدد مركبة للوحدة.'),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n?.orgUnitAnalyticsOpen ?? 'أداء الوحدة',
              icon: const Icon(Icons.insights_rounded, size: 20),
              onPressed: _busy
                  ? null
                  : () => showUnitAnalyticsSheet(context, unit: unit),
            ),
            IconButton(
              tooltip: l10n?.orgUnitEditTitle ?? 'تعديل الوحدة',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: _busy ? null : _edit,
            ),
            if (unit.hasDriver)
              IconButton(
                tooltip: unit.isActive
                    ? (l10n?.orgUnitPause ?? 'إيقاف مؤقت')
                    : (l10n?.orgUnitActivate ?? 'تفعيل'),
                icon: Icon(
                  unit.isActive
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                  size: 22,
                ),
                onPressed: _busy ? null : _toggleStatus,
              ),
            IconButton(
              tooltip: l10n?.orgUnitDelete ?? 'حذف الوحدة',
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.error,
              ),
              onPressed: _busy ? null : _delete,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _StatusChip(
              label: unit.isVacant
                  ? (l10n?.orgUnitVacant ?? 'وحدة شاغرة')
                  : unit.isActive
                  ? (l10n?.orgUnitStatusActive ?? 'نشطة')
                  : (l10n?.orgUnitStatusPaused ?? 'مؤقوفة'),
              color: unit.isVacant
                  ? textSecondary
                  : unit.isActive
                  ? AppColors.success
                  : AppColors.notifPending,
            ),
            if (!unit.isVacant)
              _StatusChip(
                label: unit.isOnline
                    ? (l10n?.orgUnitOnline ?? 'متصل')
                    : (l10n?.orgUnitOffline ?? 'غير متصل'),
                color: unit.isOnline ? AppColors.success : textSecondary,
              ),
            if (unit.isBusy)
              _StatusChip(
                label: l10n?.orgUnitBusy ?? 'مشغولة بطلب',
                color: AppColors.notifPending,
              ),
          ],
        ),
        if (unit.hasDriver) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.person_outline_rounded, size: 15, color: textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  [
                    unit.driverName ?? '—',
                    if ((unit.driverPhone ?? '').isNotEmpty) unit.driverPhone!,
                  ].join(' • '),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (unit.specializations.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: unit.specializations
                .map(
                  (id) => _SpecChip(
                    label:
                        ServiceTypeDirectory.instance.nameFor(id, isArabic) ??
                        id,
                  ),
                )
                .toList(),
          ),
        ],
        if (canRemoveDriver) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _busy ? null : _removeDriver,
            icon: const Icon(Icons.person_remove_outlined, size: 18),
            label: Text(
              l10n?.orgUnitRemoveDriver ?? 'إزالة السائق',
              style: TextStyle(
                fontFamily: isArabic ? 'Cairo' : 'Poppins',
                fontSize: 12.5,
              ),
            ),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
          ),
        ],
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  final String label;

  const _SpecChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/service_type_directory.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'unit_specializations_selector.dart';

/// ورقة إنشاء وحدة جديدة أو تعديل وحدة قائمة.
/// تُرجع `true` عند الحفظ حتى تعيد الشاشة جلب الوحدات.
Future<bool> showOrgUnitEditorSheet(
  BuildContext context, {
  required MyOrg org,
  OrgUnit? unit,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _OrgUnitEditorSheet(org: org, unit: unit),
  );
  return result ?? false;
}

class _OrgUnitEditorSheet extends StatefulWidget {
  final MyOrg org;
  final OrgUnit? unit;

  const _OrgUnitEditorSheet({required this.org, this.unit});

  @override
  State<_OrgUnitEditorSheet> createState() => _OrgUnitEditorSheetState();
}

class _OrgUnitEditorSheetState extends State<_OrgUnitEditorSheet> {
  late final TextEditingController _label;
  late final TextEditingController _make;
  late final TextEditingController _model;
  late final TextEditingController _year;
  late final TextEditingController _plate;
  late final TextEditingController _color;
  late List<String> _specializations;

  bool _saving = false;

  bool get _isEdit => widget.unit != null;

  @override
  void initState() {
    super.initState();
    final unit = widget.unit;
    _label = TextEditingController(text: unit?.label ?? '');
    _make = TextEditingController(text: unit?.make ?? '');
    _model = TextEditingController(text: unit?.model ?? '');
    _year = TextEditingController(
      text: unit?.year == null ? '' : '${unit!.year}',
    );
    _plate = TextEditingController(text: unit?.plateNumber ?? '');
    _color = TextEditingController(text: unit?.color ?? '');
    _specializations = List<String>.from(
      unit?.specializations ?? widget.org.services,
    );
    ServiceTypeDirectory.instance.ensureLoaded();
  }

  @override
  void dispose() {
    _label.dispose();
    _make.dispose();
    _model.dispose();
    _year.dispose();
    _plate.dispose();
    _color.dispose();
    super.dispose();
  }

  String? _trim(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final client = Supabase.instance.client;
      final year = int.tryParse(_year.text.trim());
      if (_isEdit) {
        final id = widget.unit!.id;
        await client.rpc(
          'update_org_unit',
          params: {
            'p_unit_id': id,
            'p_label': _trim(_label),
            'p_make': _trim(_make),
            'p_model': _trim(_model),
            'p_year': year,
            'p_plate_number': _trim(_plate),
            'p_color': _trim(_color),
          },
        );
        await client.rpc(
          'set_org_unit_specializations',
          params: {
            'p_unit_id': id,
            'p_service_type_ids': _specializations,
          },
        );
      } else {
        await client.rpc(
          'create_org_unit',
          params: {
            'p_label': _trim(_label),
            'p_make': _trim(_make),
            'p_model': _trim(_model),
            'p_year': year,
            'p_plate_number': _trim(_plate),
            'p_color': _trim(_color),
            'p_service_type_ids': _specializations,
          },
        );
      }
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        _isEdit
            ? (l10n?.orgUnitUpdated ?? 'تم تحديث الوحدة.')
            : (l10n?.orgUnitCreated ?? 'تمت إضافة الوحدة.'),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit
                    ? (l10n?.orgUnitEditTitle ?? 'تعديل الوحدة')
                    : (l10n?.orgUnitAddTitle ?? 'وحدة جديدة'),
                style: TextStyle(
                  fontFamily: isArabic ? 'Zain' : 'Poppins',
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 16),
              _field(
                controller: _label,
                label: l10n?.orgUnitLabelField ?? 'اسم الوحدة',
                hint: l10n?.orgUnitLabelHint ?? 'مثال: ورشة المعادي',
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _make,
                      label: l10n?.orgUnitMake ?? 'الماركة',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      controller: _model,
                      label: l10n?.orgUnitModel ?? 'الموديل',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _year,
                      label: l10n?.orgUnitYear ?? 'سنة الصنع',
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      controller: _plate,
                      label: l10n?.orgUnitPlate ?? 'رقم اللوحة',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _field(
                controller: _color,
                label: l10n?.orgUnitColor ?? 'اللون',
              ),
              const SizedBox(height: 18),
              Text(
                l10n?.orgUnitSpecializations ?? 'التخصصات',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              UnitSpecializationsSelector(
                selectedIds: _specializations,
                isArabic: isArabic,
                onChanged: (updated) =>
                    setState(() => _specializations = updated),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        )
                      : Text(
                          l10n?.orgUnitSave ?? 'حفظ',
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
      ),
    );
  }
}

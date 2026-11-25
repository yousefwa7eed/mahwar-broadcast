import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/models/vehicle_catalog.dart';
import '../../../core/models/vehicle_selection.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/work_mode_notice.dart';
import '../../../l10n/app_localizations.dart';
import '../../vehicles/vehicle_picker_screen.dart';
import '../../vehicles/widgets/vehicle_selection_card.dart';
import '../org_dashboard_data.dart';

/// بطاقة جاهزية الحساب كما يحسبها الخادم (`get_my_org`): ظاهر للعملاء، أو
/// جاهز وغير متاح، أو ناقصه خطوات مسمّاة. نفس البطاقة تُستخدم في لوحة المؤسسة
/// وفي الصفحة الرئيسية للمزوّد.
class OrgReadinessCard extends StatelessWidget {
  final MyOrg org;
  final bool isDark;

  /// يُستدعى بكود الناقص (أو بكود أول ناقص من الزر) لتفتح الشاشة المستضيفة
  /// المكان الصحيح: إنشاء وحدة، تعديل وحدة، كود الورشة، أو إقرار طريقة العمل.
  final ValueChanged<String>? onAction;

  const OrgReadinessCard({
    super.key,
    required this.org,
    required this.isDark,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    // خادم قديم لا يرسل الجاهزية: لا نعرض عنوان «ناقصك» بدون بنود.
    if (!org.hasReadiness) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isOk = org.isReady && org.isOnline;
    final tint = isOk ? AppColors.success : AppColors.warning;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final title = isOk
        ? (l10n?.readinessVisibleLabel ?? 'ظاهر للعملاء')
        : org.isReady
        ? (l10n?.readinessReadyOfflineLabel ?? 'جاهز، لكن غير متاح')
        : (l10n?.readinessMissingTitle ?? 'ناقصك عشان تظهر للعملاء');

    final firstMissing = org.missing.isEmpty ? null : org.missing.first;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tint.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isOk
                    ? Icons.verified_rounded
                    : Icons.warning_amber_rounded,
                size: 20,
                color: tint,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isOk)
            _body(
              org.workMode == 'workshop_only'
                  ? (l10n?.readinessVisibleWorkshopBody ??
                      'حسابك جاهز — ظهورك بموقع الورشة على الخريطة، وطلبات الطوارئ والطريق مش بتوصلك لأنك بدون عربية خدمة.')
                  : (l10n?.readinessVisibleBody ??
                      'حسابك جاهز ومتاح — هيظهر في الطلبات القريبة اللي تخص تخصصاتك.'),
              secondary,
            )
          else if (org.isReady)
            _body(
              l10n?.readinessReadyOfflineBody ??
                  'كل حاجة جاهزة — فعّل «متاح» من الصفحة الرئيسية عشان تستقبل الطلبات.',
              secondary,
            )
          else ...[
            // كل ناقص بند قابل للضغط وبياخد صاحبه على مكان الحل بالظبط.
            for (final code in org.missing)
              _missingRow(
                context: context,
                code: code,
                text: _missingText(code, l10n),
                color: secondary,
                primary: primary,
                isArabic: isArabic,
              ),
            if (firstMissing != null && onAction != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => onAction!(firstMissing),
                  child: Text(
                    _ctaLabel(firstMissing, l10n),
                    style: TextStyle(
                      fontFamily: isArabic ? 'Cairo' : 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.orangePrimary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _missingRow({
    required BuildContext context,
    required String code,
    required String text,
    required Color color,
    required Color primary,
    required bool isArabic,
  }) {
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.circle, size: 5, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              height: 1.6,
              color: color,
            ),
          ),
        ),
        if (onAction != null) ...[
          const SizedBox(width: 6),
          Icon(
            isArabic ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.orangePrimary,
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: onAction == null
          ? content
          : InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onAction!(code),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: content,
              ),
            ),
    );
  }

  String _ctaLabel(String code, AppLocalizations? l10n) {
    switch (code) {
      case 'declare_work_mode':
        return l10n?.readinessCtaDeclare ?? 'أعلن طريقة عملك';
      case 'add_unit':
        return l10n?.readinessCtaAddUnit ?? 'أضف أول وحدة';
      case 'assign_driver':
        return l10n?.readinessCtaAssignDriver ?? 'اجلب سواق لكود الورشة';
      case 'unit_vehicle':
      case 'unit_specializations':
        return l10n?.readinessCtaEditUnit ?? 'عدّل الوحدة';
      default:
        return l10n?.readinessCtaOpenUnits ?? 'افتح الورشة';
    }
  }

  Widget _body(String text, Color color) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 12,
        height: 1.6,
        color: color,
      ),
    );
  }

  String _missingText(String code, AppLocalizations? l10n) {
    switch (code) {
      case 'declare_work_mode':
        return l10n?.readinessMissingDeclare ??
            'أعلن طريقة عملك: عندك عربية خدمة، مستعير، ولا ورشة بس.';
      case 'add_unit':
        return l10n?.readinessMissingAddUnit ??
            'ضيف أول وحدة (عربية + سواق + تخصص).';
      case 'assign_driver':
        return l10n?.readinessMissingAssignDriver ??
            'في وحدة من غير سواق — عيّن سواقًا لها.';
      case 'unit_vehicle':
        return l10n?.readinessMissingUnitVehicle ??
            'في وحدة من غير عربية مسجلة (ماركة وموديل).';
      case 'unit_specializations':
        return l10n?.readinessMissingUnitServices ??
            'في وحدة من غير تخصصات — حدد اللي بتقدمه.';
      default:
        return code;
    }
  }
}

/// ورقة إقرار/تعديل طريقة العمل للمزوّد الفردي. تُرجع `true` عند الحفظ حتى
/// تعيد الشاشة جلب `get_my_org`. العربية تُختار من مكتبة سيارات الخدمة فقط
/// عند وضع «عربية ملك».
Future<bool> showWorkModeSheet(
  BuildContext context, {
  required MyOrg org,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _WorkModeSheet(org: org),
  );
  return result ?? false;
}

class _WorkModeSheet extends StatefulWidget {
  final MyOrg org;

  const _WorkModeSheet({required this.org});

  @override
  State<_WorkModeSheet> createState() => _WorkModeSheetState();
}

class _WorkModeSheetState extends State<_WorkModeSheet> {
  static const String _own = 'own_vehicle';
  static const String _rental = 'rental';
  static const String _workshop = 'workshop_only';

  String? _mode;
  VehicleSelection? _selection;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _mode = widget.org.workMode;
  }

  Future<void> _pickVehicle() async {
    final selection = await Navigator.of(context).push<VehicleSelection>(
      MaterialPageRoute(
        builder: (_) => VehiclePickerScreen(library: VehicleLibrary.service),
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _selection = selection);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_mode == null || _saving) return;
    setState(() => _saving = true);
    try {
      final vehicle = _mode == _own ? _selection : null;
      await Supabase.instance.client.rpc(
        'set_my_work_mode',
        params: {
          'p_mode': _mode,
          'p_vehicle_make': vehicle?.brand.nameAr,
          'p_vehicle_model': vehicle?.model.nameAr,
          'p_vehicle_year': vehicle?.modelYear,
          'p_vehicle_plate': vehicle == null || vehicle.plateNumber.isEmpty
              ? null
              : vehicle.plateNumber,
          'p_vehicle_color': vehicle?.color?.nameAr,
        },
      );
      if (!mounted) return;
      // الشكر يظهر في الرئيسية مرة واحدة بعد رجوعه لها، لا كتوست لحظي
      // يختفي قبل أن يقرأه.
      WorkModeNotice.pending = true;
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
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n?.providerWorkModeTitle ?? 'طريقة عملك',
              style: TextStyle(
                fontFamily: isArabic ? 'Zain' : 'Poppins',
                fontSize: 21,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n?.providerWorkModeBody ??
                  'وضّح إزاي هتشتغل — ده اللي بيحدد ظهورك للعملاء.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 14),
            _option(
              value: _own,
              icon: Icons.directions_car_filled_rounded,
              title: l10n?.providerWorkModeOwn ?? 'عندي عربية خدمة ملكي',
              desc:
                  l10n?.providerWorkModeOwnDesc ??
                  'هتظهر للعملاء بعربيتك المسجلة.',
              isArabic: isArabic,
              isDark: isDark,
            ),
            const SizedBox(height: 8),
            _option(
              value: _rental,
              icon: Icons.car_rental_rounded,
              title:
                  l10n?.providerWorkModeRental ??
                  'بستعير أو بستأجر حسب الطلب',
              desc:
                  l10n?.providerWorkModeRentalDesc ??
                  'هتظهر للعملاء، والعربية بتتنسق عند تأكيد الطلب.',
              isArabic: isArabic,
              isDark: isDark,
            ),
            const SizedBox(height: 8),
            _option(
              value: _workshop,
              icon: Icons.home_repair_service_rounded,
              title:
                  l10n?.providerWorkModeWorkshop ??
                  'مفيش عربية خدمة — شغل ورشة/معدات',
              desc:
                  l10n?.providerWorkModeWorkshopDesc ??
                  'ظهورك بموقع الورشة فقط، ومش هتستلم طلبات طوارئ.',
              isArabic: isArabic,
              isDark: isDark,
            ),
            if (_mode == _own) ...[
              const SizedBox(height: 12),
              VehicleSelectionCard(
                selection: _selection,
                onTap: _pickVehicle,
                placeholder:
                    l10n?.providerServiceVehiclePick ?? 'اختيار سيارة الخدمة',
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _mode == null || _saving ? null : _save,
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
    );
  }

  Widget _option({
    required String value,
    required IconData icon,
    required String title,
    required String desc,
    required bool isArabic,
    required bool isDark,
  }) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final selected = _mode == value;

    return Material(
      color: selected
          ? AppColors.orangePrimary.withValues(alpha: 0.10)
          : (isDark ? Colors.white : Colors.grey).withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() {
          _mode = value;
          if (value != _own) _selection = null;
        }),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.orangePrimary : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? AppColors.orangePrimary : secondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      desc,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        height: 1.4,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected
                    ? AppColors.orangePrimary
                    : secondary.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

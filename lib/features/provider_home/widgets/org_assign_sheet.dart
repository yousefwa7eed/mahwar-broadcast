import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/input_lock.dart';
import '../../../l10n/app_localizations.dart';
import '../../org_dashboard/org_dashboard_data.dart';

/// ورقة «اسند الطلب لوحدة» — قرار المدير اليدوي: وحدة واحدة، عرض دقيقتين.
///
/// الشروط تُعرض قبل الاختيار وتُفرض خادمياً بعدها: الوحدة نشطة، عليها سواق،
/// متصلة الآن، غير مشغولة، وتخصصها يغطي خدمة الطلب. في وضع تسعير المؤسسة
/// يُطلب السعر ووقت الوصول إن لم يكونا محددين — العرض لا يُرسل بلا سعر.
Future<bool> showOrgAssignSheet(
  BuildContext context, {
  required String orderId,
  required String serviceTypeId,
  required MyOrg org,
  required bool isPriced,
  String? serviceName,
  bool reassign = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _OrgAssignSheet(
      orderId: orderId,
      serviceTypeId: serviceTypeId,
      org: org,
      isPriced: isPriced,
      serviceName: serviceName,
      reassign: reassign,
    ),
  );
  return result == true;
}

class _OrgAssignSheet extends StatefulWidget {
  final String orderId;
  final String serviceTypeId;
  final MyOrg org;
  final bool isPriced;
  final String? serviceName;
  final bool reassign;

  const _OrgAssignSheet({
    required this.orderId,
    required this.serviceTypeId,
    required this.org,
    required this.isPriced,
    required this.serviceName,
    required this.reassign,
  });

  @override
  State<_OrgAssignSheet> createState() => _OrgAssignSheetState();
}

class _OrgAssignSheetState extends State<_OrgAssignSheet> {
  final SupabaseClient _client = Supabase.instance.client;
  final TextEditingController _price = TextEditingController();
  final TextEditingController _eta = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  List<OrgUnit> _units = const [];
  bool _loading = true;
  bool _failed = false;
  bool _showAll = false;
  bool _submitting = false;
  bool _submitted = false;
  String? _selectedId;
  String? _priceError;
  String? _etaError;

  bool get _needsPrice => widget.org.isOrgPricing && !widget.isPriced;

  @override
  void initState() {
    super.initState();
    _loadUnits();
  }

  @override
  void dispose() {
    _price.dispose();
    _eta.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _loadUnits() async {
    try {
      final raw = await _client.rpc('list_org_units');
      if (!mounted) return;
      final units = raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(OrgUnit.fromJson)
                .toList(growable: false)
          : const <OrgUnit>[];
      setState(() {
        _units = units;
        _loading = false;
        _failed = false;
      });
    } catch (e) {
      if (!mounted) return;
      debugPrint('[OrgAssign] units load failed: $e');
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  bool _eligible(OrgUnit unit) =>
      unit.isActive &&
      unit.hasDriver &&
      unit.isOnline &&
      !unit.isBusy &&
      unit.specializations.contains(widget.serviceTypeId);

  String? _ineligibleLabel(AppLocalizations? l10n, OrgUnit unit) {
    if (!unit.isActive) return l10n?.orgAssignNoDriverLabel ?? 'من غير سواق';
    if (!unit.hasDriver) return l10n?.orgAssignNoDriverLabel ?? 'من غير سواق';
    if (unit.isBusy) return l10n?.orgAssignBusyLabel ?? 'مشغولة';
    if (!unit.isOnline) return l10n?.orgAssignOfflineLabel ?? 'أوفلاين';
    if (!unit.specializations.contains(widget.serviceTypeId)) {
      return l10n?.orgAssignSpecMismatchLabel ?? 'تخصص مختلف';
    }
    return null;
  }

  Future<void> _submit(AppLocalizations? l10n) async {
    final unitId = _selectedId;
    if (unitId == null || _submitting) return;

    double? price;
    int? eta;
    if (_needsPrice) {
      price = double.tryParse(_price.text.trim().replaceAll(',', '.'));
      eta = int.tryParse(_eta.text.trim());
      setState(() {
        _priceError = (price == null || price <= 0)
            ? (l10n?.driverOfferPriceInvalid ?? 'اكتب سعر صحيح أكبر من صفر.')
            : null;
        _etaError = (eta == null || eta < 1 || eta > 180)
            ? (l10n?.driverOfferEtaInvalid ??
                  'اكتب وقت وصول صحيح (من 1 إلى 180 دقيقة).')
            : null;
      });
      if (_priceError != null || _etaError != null) return;
    }

    setState(() => _submitting = true);
    try {
      await InputLock.instance.run(() async {
        if (_needsPrice) {
          await _client.rpc(
            'provider_set_price',
            params: {
              'p_order_id': widget.orderId,
              'p_price': price,
              'p_eta_minutes': eta,
              'p_notes': _notes.text.trim().isEmpty
                  ? null
                  : _notes.text.trim(),
            },
          );
        }
        await _client.rpc(
          'assign_order_to_unit',
          params: {'p_order_id': widget.orderId, 'p_unit_id': unitId},
        );
      });
      if (!mounted) return;
      _submitted = true;
      AppMessenger.showSuccessToast(
        context,
        l10n?.orgAssignSentToast ?? 'العرض اتبعت للسواق — عنده دقيقتين للرد.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final eligible = _units.where(_eligible).toList(growable: false);
    final visible = _showAll ? _units : eligible;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.reassign
                  ? (l10n?.orgReassignAction ?? 'إعادة إسناد لوحدة تانية')
                  : (l10n?.orgAssignSheetTitle ?? 'اسند الطلب لوحدة'),
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n?.orgAssignSheetSubtitle ??
                  'الوحدات المتاحة للخدمة دي — العرض بيوصل للسواق لمدة دقيقتين.',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                height: 1.5,
                color: secondary,
              ),
            ),
            if (_needsPrice) ...[
              const SizedBox(height: 12),
              Text(
                l10n?.orgAssignPriceRequiredHint ??
                    'حدد السعر ووقت الوصول الأول — العرض بيوصل للسواق بالسعر ده.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.5,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            l10n?.orgAssignPriceLabel ?? 'السعر (ج.م)',
                        errorText: _priceError,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _eta,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText:
                            l10n?.orgAssignEtaLabel ?? 'وقت الوصول (دقيقة)',
                        errorText: _etaError,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notes,
                maxLines: 2,
                maxLength: 200,
                decoration: InputDecoration(
                  labelText:
                      l10n?.orgAssignNotesLabel ?? 'ملاحظات للسواق (اختياري)',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _failed
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          l10n?.orgLoadError ??
                              'تعذّر تحميل وحدات المؤسسة. حاول تاني.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            color: secondary,
                          ),
                        ),
                      ),
                    )
                  : visible.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Text(
                        l10n?.orgAssignNoUnits ??
                            'مفيش وحدة متاحة دلوقتي — دقق على إعدادات وحداتك في «ورشتي».',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13,
                          height: 1.5,
                          color: secondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final unit = visible[i];
                        final ok = _eligible(unit);
                        return _unitRow(
                          l10n: l10n,
                          unit: unit,
                          eligible: ok,
                          reason: ok ? null : _ineligibleLabel(l10n, unit),
                          selected: _selectedId == unit.id,
                          primary: primary,
                          secondary: secondary,
                          isDark: isDark,
                        );
                      },
                    ),
            ),
            if (!_loading && !_failed && eligible.length < _units.length) ...[
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => setState(() => _showAll = !_showAll),
                child: Text(
                  _showAll
                      ? (l10n?.cancelAction ?? 'تراجع')
                      : (l10n?.orgAssignShowAll ?? 'اعرض الوحدات غير المناسبة برضه'),
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _selectedId == null || _submitting || _submitted
                  ? null
                  : () => _submit(l10n),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      l10n?.orgAssignConfirm ?? 'إسناد وإرسال العرض',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _unitRow({
    required AppLocalizations? l10n,
    required OrgUnit unit,
    required bool eligible,
    required String? reason,
    required bool selected,
    required Color primary,
    required Color secondary,
    required bool isDark,
  }) {
    final vehicle = unit.vehicleLabel;
    final driver =
        (unit.driverName ?? '').trim().isEmpty
        ? (l10n?.orgAssignDriverFallback ?? 'السواق')
        : unit.driverName!;
    return InkWell(
      onTap: eligible ? () => setState(() => _selectedId = unit.id) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.orangePrimary.withValues(alpha: 0.10)
              : (isDark ? AppColors.darkCard : AppColors.lightCard),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? AppColors.orangePrimary
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: eligible
                  ? (selected ? AppColors.orangePrimary : secondary)
                  : secondary.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (unit.label ?? '').trim().isEmpty
                        ? '${l10n?.orgAssignDriverFallback ?? 'السواق'} — $driver'
                        : unit.label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: eligible
                          ? primary
                          : primary.withValues(alpha: 0.55),
                    ),
                  ),
                  Text(
                    [
                      driver,
                      if ((vehicle ?? '').isNotEmpty) vehicle!,
                      ?reason,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      color: reason != null
                          ? AppColors.error.withValues(alpha: 0.85)
                          : secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

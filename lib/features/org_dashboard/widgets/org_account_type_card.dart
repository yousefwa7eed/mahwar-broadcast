import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';

/// نوع الحساب: مزوّد فردي ⇄ مؤسسة.
///
/// الترقية إلى مؤسسة تتطلب رقم سجل تجاري (مثل التسجيل)، ثم تفتح كود الانضمام
/// وإدارة الوحدات. العودة إلى فردي لا تتم إلا بوحدة واحدة يملكها صاحب الحساب،
/// وطلبات الانضمام المعلّقة تُرفض تلقائيًا من السيرفر.
class OrgAccountTypeCard extends StatefulWidget {
  final MyOrg org;
  final bool isDark;
  final VoidCallback onChanged;

  const OrgAccountTypeCard({
    super.key,
    required this.org,
    required this.isDark,
    required this.onChanged,
  });

  @override
  State<OrgAccountTypeCard> createState() => _OrgAccountTypeCardState();
}

class _OrgAccountTypeCardState extends State<OrgAccountTypeCard> {
  bool _saving = false;

  Future<void> _upgrade() async {
    final reg = await _askCommercialReg();
    if (reg == null || !mounted) return;
    await _apply('company', reg);
  }

  Future<void> _downgrade() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.orgDowngradeToIndividual ?? 'التحويل إلى مزوّد فردي',
      message:
          l10n?.orgDowngradeBody ??
          'يعود الحساب لوحدة واحدة بلا سواقين. أزل السواقين من الوحدات واحتفظ بوحدة واحدة فقط قبل التحويل، وستُرفض طلبات الانضمام المعلّقة. متابعة؟',
      confirmLabel: l10n?.orgDowngradeToIndividual ?? 'التحويل إلى مزوّد فردي',
      confirmColor: AppColors.orangePrimary,
    );
    if (confirmed != true || !mounted) return;
    await _apply('individual', null);
  }

  Future<void> _apply(String type, String? commercialReg) async {
    final l10n = AppLocalizations.of(context);
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.rpc(
        'update_org_type',
        params: {'p_org_type': type, 'p_commercial_reg_no': ?commercialReg},
      );
      if (!mounted) return;
      setState(() => _saving = false);
      AppMessenger.showToast(
        context,
        type == 'company'
            ? (l10n?.orgUpgradeDone ?? 'تم تحويل حسابك إلى مؤسسة.')
            : (l10n?.orgDowngradeDone ?? 'تم تحويل حسابك إلى مزوّد فردي.'),
      );
      widget.onChanged();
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

  Future<String?> _askCommercialReg() {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final controller = TextEditingController(text: widget.org.commercialRegNo);

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            l10n?.orgUpgradeToCompany ?? 'التحويل إلى مؤسسة',
            style: const TextStyle(
              fontFamily: 'Zain',
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n?.orgUpgradeBody ??
                    'ستتمكن من إضافة وحدات وسواقين ينضمون بكود المؤسسة بعد موافقتك.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  height: 1.55,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                onChanged: (_) => setDialogState(() {}),
                decoration: InputDecoration(
                  labelText: l10n?.orgCommercialRegLabel ?? 'رقم السجل التجاري',
                  hintText:
                      l10n?.orgCommercialRegHint ?? 'رقم السجل التجاري للمؤسسة',
                  prefixIcon: const Icon(Icons.assignment_ind_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                l10n?.cancelAction ?? 'تراجع',
                style: TextStyle(fontFamily: 'Cairo', color: textSecondary),
              ),
            ),
            TextButton(
              onPressed: controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(ctx).pop(controller.text.trim()),
              child: Text(
                l10n?.orgUpgradeToCompany ?? 'التحويل إلى مؤسسة',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontWeight: FontWeight.bold,
                  color: AppColors.orangePrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final isCompany = widget.org.isCompany;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return OrgSectionCard(
      isDark: isDark,
      children: [
        OrgSectionHeader(
          icon: Icons.swap_horiz_rounded,
          title: l10n?.orgSignupTypeTitle ?? 'نوع الحساب',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              isCompany ? Icons.business_rounded : Icons.person_rounded,
              color: AppColors.orangePrimary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCompany
                        ? (l10n?.orgTypeCompany ?? 'مؤسسة')
                        : (l10n?.orgTypeIndividual ?? 'مزوّد فردي'),
                    style: TextStyle(
                      fontFamily: isArabic ? 'Cairo' : 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isCompany
                        ? (l10n?.orgTypeCompanyDesc ?? '')
                        : (l10n?.orgTypeIndividualDesc ?? ''),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      height: 1.5,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : (isCompany ? _downgrade : _upgrade),
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    isCompany ? Icons.person_rounded : Icons.business_rounded,
                    size: 18,
                  ),
            label: Text(
              isCompany
                  ? (l10n?.orgDowngradeToIndividual ?? 'التحويل إلى مزوّد فردي')
                  : (l10n?.orgUpgradeToCompany ?? 'التحويل إلى مؤسسة'),
              style: TextStyle(
                fontFamily: isArabic ? 'Cairo' : 'Poppins',
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

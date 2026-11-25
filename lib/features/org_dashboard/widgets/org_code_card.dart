import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';

/// حمولة QR كود المؤسسة.
///
/// مثل QR هوية السائق: لا رابط `mahwar://` بعد — الملف العام للمؤسسة يأتي في
/// المرحلة 4، فلا نرمّز كودًا يفتح مسارًا غير موجود. المسح اليوم يُظهر الكود
/// نصًّا ليُدخل في شاشة انضمام السائق.
String buildOrgCodePayload(String code) => 'MAHWAR-ORG:$code';

/// كود انضمام السواق: عرض كبير + QR + نسخ + تجديد (بتأكيد).
class OrgCodeCard extends StatefulWidget {
  final MyOrg org;
  final bool isDark;

  /// إعادة جلب بيانات المؤسسة بعد تجديد الكود.
  final VoidCallback onChanged;

  const OrgCodeCard({
    super.key,
    required this.org,
    required this.isDark,
    required this.onChanged,
  });

  @override
  State<OrgCodeCard> createState() => _OrgCodeCardState();
}

class _OrgCodeCardState extends State<OrgCodeCard> {
  bool _regenerating = false;

  Future<void> _copy(String code) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    AppMessenger.showToast(context, l10n?.orgCodeCopied ?? 'تم نسخ الكود.');
  }

  Future<void> _regenerate() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n?.orgCodeRegenerate ?? 'تجديد الكود',
      message:
          l10n?.orgCodeRegenerateConfirm ??
          'سيتوقف الكود الحالي عن قبول انضمامات جديدة. السواقون الحاليون لا يتأثرون. تجديد الكود؟',
      confirmLabel: l10n?.orgCodeRegenerate ?? 'تجديد الكود',
      confirmColor: AppColors.orangePrimary,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _regenerating = true);
    try {
      await Supabase.instance.client.rpc('regenerate_org_code');
      if (!mounted) return;
      setState(() => _regenerating = false);
      AppMessenger.showToast(
        context,
        l10n?.orgCodeRegenerated ?? 'تم تجديد كود الانضمام.',
      );
      widget.onChanged();
    } catch (e) {
      if (!mounted) return;
      setState(() => _regenerating = false);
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
    final code = widget.org.orgCode ?? '——————';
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
          icon: Icons.qr_code_2_rounded,
          title: l10n?.orgCodeTitle ?? 'كود انضمام السواق',
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: QrImageView(
                data: buildOrgCodePayload(code),
                version: QrVersions.auto,
                size: 92,
                backgroundColor: Colors.white,
                padding: EdgeInsets.zero,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: Colors.black,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Colors.black,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    code,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 3,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n?.orgCodeHint ??
                        'شارك هذا الكود مع السواقين للانضمام إلى مؤسستك بعد موافقتك.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.5,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(code),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(
                  l10n?.orgCodeCopy ?? 'نسخ',
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextButton.icon(
                onPressed: _regenerating ? null : _regenerate,
                icon: _regenerating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  l10n?.orgCodeRegenerate ?? 'تجديد الكود',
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
    );
  }
}

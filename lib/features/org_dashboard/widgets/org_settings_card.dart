import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';
import 'org_section_card.dart';

/// وضعا المؤسسة: توزيع الطلبات (يدوي/عام) ومن يحدد السعر (السائق/المؤسسة).
/// التغيير يُطبَّق فورًا عبر `update_org_settings` ثم نعيد جلب بيانات المؤسسة.
class OrgSettingsCard extends StatefulWidget {
  final MyOrg org;
  final bool isDark;
  final VoidCallback onChanged;

  const OrgSettingsCard({
    super.key,
    required this.org,
    required this.isDark,
    required this.onChanged,
  });

  @override
  State<OrgSettingsCard> createState() => _OrgSettingsCardState();
}

class _OrgSettingsCardState extends State<OrgSettingsCard> {
  bool _saving = false;

  Future<void> _update({
    String? dispatchMode,
    String? pricingMode,
  }) async {
    final l10n = AppLocalizations.of(context);
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await Supabase.instance.client.rpc(
        'update_org_settings',
        params: {
          'p_dispatch_mode': ?dispatchMode,
          'p_pricing_mode': ?pricingMode,
        },
      );
      if (!mounted) return;
      setState(() => _saving = false);
      AppMessenger.showToast(
        context,
        l10n?.orgSettingsSaved ?? 'تم حفظ الإعدادات.',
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final isDark = widget.isDark;
    final org = widget.org;

    return OrgSectionCard(
      isDark: isDark,
      children: [
        OrgSectionHeader(
          icon: Icons.tune_rounded,
          title: l10n?.orgSettingsTitle ?? 'إعدادات التوزيع والتسعير',
        ),
        const SizedBox(height: 14),
        _ModeGroup(
          title: l10n?.orgDispatchModeTitle ?? 'توزيع الطلبات',
          options: [
            _ModeOption(
              key: 'manual',
              label: l10n?.orgDispatchManual ?? 'يدوي',
              description:
                  l10n?.orgDispatchManualDesc ??
                  'أنت تسند كل طلب لوحدة بنفسك.',
            ),
            _ModeOption(
              key: 'broadcast',
              label: l10n?.orgDispatchBroadcast ?? 'عام',
              description:
                  l10n?.orgDispatchBroadcastDesc ??
                  'الطلب يظهر لكل وحدات المؤسسة.',
            ),
          ],
          selected: org.dispatchMode,
          isArabic: isArabic,
          enabled: !_saving,
          onSelected: (key) => _update(dispatchMode: key),
        ),
        const SizedBox(height: 18),
        _ModeGroup(
          title: l10n?.orgPricingModeTitle ?? 'من يحدد السعر؟',
          options: [
            _ModeOption(
              key: 'driver',
              label: l10n?.orgPricingDriver ?? 'السائق',
              description:
                  l10n?.orgPricingDriverDesc ?? 'كل سائق يسعّر الطلب بنفسه.',
            ),
            _ModeOption(
              key: 'org',
              label: l10n?.orgPricingOrg ?? 'المؤسسة',
              description:
                  l10n?.orgPricingOrgDesc ??
                  'أنت تسعّر الطلبات نيابة عن السواق.',
            ),
          ],
          selected: org.pricingMode,
          isArabic: isArabic,
          enabled: !_saving,
          onSelected: (key) => _update(pricingMode: key),
        ),
      ],
    );
  }
}

class _ModeOption {
  final String key;
  final String label;
  final String description;

  const _ModeOption({
    required this.key,
    required this.label,
    required this.description,
  });
}

class _ModeGroup extends StatelessWidget {
  final String title;
  final List<_ModeOption> options;
  final String selected;
  final bool isArabic;
  final bool enabled;
  final ValueChanged<String> onSelected;

  const _ModeGroup({
    required this.title,
    required this.options,
    required this.selected,
    required this.isArabic,
    required this.enabled,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final selectedOption = options.firstWhere(
      (o) => o.key == selected,
      orElse: () => options.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: ChoiceChip(
                  label: Center(
                    child: Text(
                      options[i].label,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  selected: options[i].key == selected,
                  selectedColor: AppColors.orangePrimary,
                  labelStyle: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontWeight: FontWeight.bold,
                    color: options[i].key == selected ? Colors.white : null,
                  ),
                  onSelected: enabled
                      ? (value) {
                          if (value) onSelected(options[i].key);
                        }
                      : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          selectedOption.description,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.6,
            color: textSecondary,
          ),
        ),
      ],
    );
  }
}

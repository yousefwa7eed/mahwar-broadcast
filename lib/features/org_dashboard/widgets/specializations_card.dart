import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/app_messenger.dart';
import '../../../l10n/app_localizations.dart';
import 'org_section_card.dart';

/// تخصصات المزوّد داخل صفحة «ورشتي»: شرائح من `service_types` تُحفظ في
/// `provider_specializations` (نفس مسار شاشة تخصصاتي السابقة).
class SpecializationsCard extends StatefulWidget {
  final bool isDark;
  final VoidCallback onChanged;

  const SpecializationsCard({
    super.key,
    required this.isDark,
    required this.onChanged,
  });

  @override
  State<SpecializationsCard> createState() => _SpecializationsCardState();
}

class _SpecializationsCardState extends State<SpecializationsCard> {
  final SupabaseClient _client = Supabase.instance.client;

  bool _isLoading = true;
  bool _isSaving = false;

  List<Map<String, dynamic>> _all = const [];
  List<String> _selected = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final typesResponse = await _client
          .from('service_types')
          .select('id, name_ar, name_en')
          .order('name_ar');
      final selectedResponse = await _client
          .from('provider_specializations')
          .select('service_type_id')
          .eq('provider_id', userId);

      if (mounted) {
        setState(() {
          _all = List<Map<String, dynamic>>.from(typesResponse);
          _selected = selectedResponse
              .map((r) => r['service_type_id'] as String)
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[SpecializationsCard] load failed: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final l10n = AppLocalizations.of(context);

    if (_selected.isEmpty) {
      AppMessenger.showToast(
        context,
        l10n?.providerSelectSpecPrompt ?? 'يرجى اختيار تخصص واحد على الأقل',
        background: AppColors.error,
      );
      return;
    }

    List<String> current = const [];
    try {
      final response = await _client
          .from('provider_specializations')
          .select('service_type_id')
          .eq('provider_id', userId);
      current = response.map((r) => r['service_type_id'] as String).toList();
    } catch (_) {}

    final toAdd = _selected.where((s) => !current.contains(s)).toList();
    final toRemove = current.where((s) => !_selected.contains(s)).toList();

    setState(() => _isSaving = true);

    try {
      if (toAdd.isNotEmpty) {
        await _client.from('provider_specializations').insert(
          toAdd
              .map((s) => {'provider_id': userId, 'service_type_id': s})
              .toList(),
        );
      }
      if (toRemove.isNotEmpty) {
        await _client
            .from('provider_specializations')
            .delete()
            .eq('provider_id', userId)
            .inFilter('service_type_id', toRemove);
      }

      if (!mounted) return;
      AppMessenger.showToast(
        context,
        l10n?.savedSuccessfully ?? 'تم الحفظ بنجاح',
        background: AppColors.success,
      );
      widget.onChanged();
    } catch (e) {
      if (mounted) {
        AppMessenger.showToast(
          context,
          AppLocalizations.of(context)?.errorSaving('$e') ??
              'حدث خطأ أثناء الحفظ: $e',
          background: AppColors.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _label(Map<String, dynamic> spec, bool isArabic) {
    final ar = spec['name_ar'] as String?;
    final en = spec['name_en'] as String?;
    if (isArabic && ar != null && ar.isNotEmpty) return ar;
    if (en != null && en.isNotEmpty) return en;
    return spec['id'] as String;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return OrgSectionCard(
      isDark: isDark,
      children: [
        OrgSectionHeader(
          icon: Icons.handyman_outlined,
          title: l10n?.mySpecializations ?? 'تخصصاتي',
        ),
        const SizedBox(height: 6),
        Text(
          l10n?.selectSpecialtiesDesc ??
              'اختر التخصصات التي تقدمها ورشتك، وستظهر لمالكي السيارات عند البحث عن الخدمات',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.6,
            color: textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(
                color: AppColors.orangePrimary,
                strokeWidth: 2.5,
              ),
            ),
          )
        else if (_all.isEmpty)
          Text(
            l10n?.noSpecialtiesAvailable ?? 'لا توجد تخصصات متاحة حالياً',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13,
              color: textSecondary,
            ),
          )
        else ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _all.map((spec) {
              final id = spec['id'] as String;
              final isSelected = _selected.contains(id);
              return FilterChip(
                label: Text(_label(spec, isArabic)),
                selected: isSelected,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selected = [..._selected, id];
                    } else {
                      _selected = _selected.where((s) => s != id).toList();
                    }
                  });
                },
                selectedColor: AppColors.orangePrimary,
                checkmarkColor: Colors.white,
                backgroundColor: isDark
                    ? AppColors.darkBackground
                    : Colors.grey.withValues(alpha: 0.1),
                labelStyle: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 12,
                  fontWeight: isSelected
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: isSelected ? Colors.white : null,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected
                        ? AppColors.orangePrimary
                        : (isDark
                              ? AppColors.darkBorder
                              : Colors.grey.withValues(alpha: 0.3)),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _isSaving ? null : _save,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.orangePrimary,
                side: BorderSide(
                  color: AppColors.orangePrimary.withValues(alpha: 0.5),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.orangePrimary,
                      ),
                    )
                  : Text(
                      l10n?.saveChanges ?? 'حفظ التعديلات',
                      style: TextStyle(
                        fontFamily: isArabic ? 'Cairo' : 'Poppins',
                        fontWeight: FontWeight.bold,
                        color: AppColors.orangePrimary,
                      ),
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

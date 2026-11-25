import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// الخطوة الثانية من الإعداد الأولي: عرض بيانات المزوّد كما هي مخزّنة
/// (قراءة فقط) ليتأكد بنفسه أنه لا يوجد شيء يحتاج تغييرًا — التعديل يبقى
/// متاحًا لاحقًا من الإعدادات.
class ProviderProfileReviewStep extends StatefulWidget {
  final VoidCallback onConfirm;
  final bool isSubmitting;

  const ProviderProfileReviewStep({
    super.key,
    required this.onConfirm,
    this.isSubmitting = false,
  });

  @override
  State<ProviderProfileReviewStep> createState() =>
      _ProviderProfileReviewStepState();
}

class _ProfileSnapshot {
  final String? fullName;
  final String? phone;
  final String? nationalId;
  final String? workshopName;
  final String? address;
  final String? scope;
  final String? orgType;
  final bool hasVehicle;
  final List<String> specializations;

  const _ProfileSnapshot({
    this.fullName,
    this.phone,
    this.nationalId,
    this.workshopName,
    this.address,
    this.scope,
    this.orgType,
    this.hasVehicle = false,
    this.specializations = const [],
  });
}

class _ProviderProfileReviewStepState extends State<ProviderProfileReviewStep> {
  final SupabaseClient _client = Supabase.instance.client;

  bool _isLoading = true;
  bool _hasError = false;
  _ProfileSnapshot _snapshot = const _ProfileSnapshot();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
      return;
    }

    try {
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      final results = await Future.wait<Object?>([
        _client
            .from('profiles')
            .select('full_name, phone_number, national_id')
            .eq('id', userId)
            .maybeSingle(),
        _client
            .from('providers')
            .select('workshop_name, address, support_scope, org_type, has_vehicle')
            .eq('id', userId)
            .maybeSingle(),
        _client
            .from('provider_specializations')
            .select('service_type_id')
            .eq('provider_id', userId),
        _client.from('service_types').select('id, name_ar, name_en'),
      ]);

      final profile = results[0] as Map<String, dynamic>?;
      final provider = results[1] as Map<String, dynamic>?;
      final selectedRows = results[2] as List<dynamic>;
      final allTypes = results[3] as List<dynamic>;

      final selectedIds = <String>{
        for (final row in selectedRows)
          if (row is Map && row['service_type_id'] != null)
            '${row['service_type_id']}',
      };
      final specNames = <String>[
        for (final row in allTypes)
          if (row is Map && selectedIds.contains('${row['id']}'))
            (isArabic ? row['name_ar'] : row['name_en'])?.toString() ?? '',
      ]..removeWhere((name) => name.isEmpty);

      if (mounted) {
        setState(() {
          _snapshot = _ProfileSnapshot(
            fullName: profile?['full_name'] as String?,
            phone: profile?['phone_number'] as String?,
            nationalId: profile?['national_id'] as String?,
            workshopName: provider?['workshop_name'] as String?,
            address: provider?['address'] as String?,
            scope: provider?['support_scope'] as String?,
            orgType: provider?['org_type'] as String?,
            hasVehicle: provider?['has_vehicle'] == true,
            specializations: specNames,
          );
          _isLoading = false;
          _hasError = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  String _scopeLabel(AppLocalizations? l10n) {
    switch (_snapshot.scope) {
      case 'emergency':
        return l10n?.supportScopeEmergency ?? 'طوارئ الطريق';
      case 'on_site':
        return l10n?.supportScopeOnSite ?? 'في الورشة';
      default:
        return l10n?.supportScopeBoth ?? 'كلاهما';
    }
  }

  String _orgTypeLabel(AppLocalizations? l10n) {
    if (_snapshot.orgType == 'company') {
      return l10n?.orgTypeCompany ?? 'مؤسسة';
    }
    return l10n?.orgTypeIndividual ?? 'فردي';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.orangePrimary),
      );
    }

    if (_hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 40, color: secondary),
              const SizedBox(height: 12),
              Text(
                l10n?.dataLoadFailed ?? 'تعذر تحميل بياناتك',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  color: primary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _hasError = false;
                  });
                  _load();
                },
                child: Text(
                  l10n?.retry ?? 'إعادة المحاولة',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final empty = l10n?.notSet ?? '—';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            children: [
              Text(
                l10n?.profileReviewHint ??
                    'راجع بياناتك كما هي الآن. إن كان كل شيء صحيحًا أكّد للمتابعة — يمكنك تعديل بياناتك في أي وقت من الإعدادات',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.6,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 16),
              _buildSection(
                isDark: isDark,
                title: l10n?.myPersonalData ?? 'بياناتي',
                icon: Icons.person_outline_rounded,
                children: [
                  _InfoRow(
                    label: l10n?.fullName ?? 'الاسم الكامل',
                    value: _snapshot.fullName ?? empty,
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.phoneNumber ?? 'رقم الهاتف',
                    value: _snapshot.phone ?? empty,
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.nationalId ?? 'الرقم القومي',
                    value: _snapshot.nationalId ?? empty,
                    isDark: isDark,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSection(
                isDark: isDark,
                title: l10n?.workshopInfo ?? 'بيانات الورشة',
                icon: Icons.storefront_outlined,
                children: [
                  _InfoRow(
                    label: l10n?.workshopName ?? 'اسم الورشة',
                    value: _snapshot.workshopName ?? empty,
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.address ?? 'العنوان',
                    value: _snapshot.address ?? empty,
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.supportScope ?? 'نطاق الدعم',
                    value: _scopeLabel(l10n),
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.orgSignupTypeTitle ?? 'نوع الحساب',
                    value: _orgTypeLabel(l10n),
                    isDark: isDark,
                  ),
                  _InfoRow(
                    label: l10n?.serviceVehicle ?? 'مركبة الخدمة',
                    value: _snapshot.hasVehicle
                        ? (l10n?.yes ?? 'نعم')
                        : (l10n?.no ?? 'لا'),
                    isDark: isDark,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildSection(
                isDark: isDark,
                title: l10n?.mySpecializations ?? 'تخصصاتي',
                icon: Icons.handyman_outlined,
                children: [
                  if (_snapshot.specializations.isEmpty)
                    Text(
                      l10n?.noSpecializationsSelected ?? 'لم تُحدَّد تخصصات',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: secondary,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in _snapshot.specializations)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.orangePrimary.withValues(
                                alpha: isDark ? 0.18 : 0.10,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                color: AppColors.orangePrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: widget.isSubmitting ? null : widget.onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: widget.isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Text(
                      l10n?.confirmProfileData ?? 'البيانات صحيحة — ابدأ',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSection({
    required bool isDark,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: secondary),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;

  const _InfoRow({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: secondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

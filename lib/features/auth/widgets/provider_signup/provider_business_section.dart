import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/workplace_map_picker.dart';
import '../../../../l10n/app_localizations.dart';
import '../specialization_chips_widget.dart';
import 'provider_signup_controllers.dart';
import 'signup_form_style.dart';

class ProviderBusinessSection extends StatelessWidget {
  final ProviderSignupControllers controllers;
  final bool isArabic;
  final bool isDark;
  final bool isLocating;
  final List<String> selectedSpecializations;
  final ValueChanged<List<String>> onSpecializationsChanged;
  final String supportScope;
  final ValueChanged<String> onSupportScopeChanged;
  final WorkplaceLocation? workplace;
  final VoidCallback onPickWorkplace;
  final VoidCallback onPickCurrentLocation;

  /// 'individual' (وحدة واحدة بدون سواقين) أو 'company' (مؤسسة بكود ووحدات).
  final String orgType;
  final ValueChanged<String> onOrgTypeChanged;

  const ProviderBusinessSection({
    super.key,
    required this.controllers,
    required this.isArabic,
    required this.isDark,
    required this.isLocating,
    required this.selectedSpecializations,
    required this.onSpecializationsChanged,
    required this.supportScope,
    required this.onSupportScopeChanged,
    required this.workplace,
    required this.onPickWorkplace,
    required this.onPickCurrentLocation,
    required this.orgType,
    required this.onOrgTypeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SignupSectionCard(
      title: l10n?.providerWorkshopSectionTitle ?? 'بيانات الورشة والخدمة',
      icon: Icons.storefront_rounded,
      isDark: isDark,
      isArabic: isArabic,
      children: [
        _buildOrgTypeSelector(l10n),
        const SizedBox(height: 18),
        TextFormField(
          controller: controllers.workshop,
          keyboardType: TextInputType.text,
          decoration: signupInputDecoration(
            label:
                l10n?.workshopName ??
                (isArabic
                    ? 'اسم التوكيل / الورشة / الشهرة'
                    : 'Workshop Name'),
            icon: Icons.storefront_rounded,
            isDark: isDark,
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n?.providerWorkshopRequired ??
                  'يرجى إدخال اسم الورشة أو التوكيل';
            }
            return null;
          },
        ),
        if (orgType == 'company') ...[
          const SizedBox(height: 14),
          TextFormField(
            controller: controllers.commercialReg,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: signupInputDecoration(
              label:
                  l10n?.orgCommercialRegLabel ?? 'رقم السجل التجاري',
              hintText:
                  l10n?.orgCommercialRegHint ??
                  'رقم السجل التجاري للمؤسسة',
              icon: Icons.assignment_ind_outlined,
              isDark: isDark,
            ),
            validator: (value) {
              if (orgType != 'company') return null;
              if (value == null || value.trim().isEmpty) {
                return l10n?.signupMissingCommercialReg ??
                    'أدخل رقم السجل التجاري للمؤسسة.';
              }
              return null;
            },
          ),
        ],
        const SizedBox(height: 14),
        TextFormField(
          controller: controllers.address,
          keyboardType: TextInputType.streetAddress,
          maxLines: 2,
          decoration: signupInputDecoration(
            label:
                l10n?.address ?? (isArabic ? 'العنوان التفصيلي' : 'Address'),
            hintText:
                l10n?.providerAddressHint ??
                'حدد موقعك تلقائيًا أو اكتب العنوان يدويًا',
            icon: Icons.location_on_outlined,
            isDark: isDark,
            suffixIcon: isLocating
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.orangePrimary,
                    ),
                  )
                : IconButton(
                    icon: const Icon(
                      Icons.my_location_rounded,
                      color: AppColors.orangePrimary,
                    ),
                    tooltip:
                        l10n?.providerLocateTooltip ??
                        'تحديد موقعي وكتابة العنوان تلقائيًا',
                    onPressed: onPickCurrentLocation,
                  ),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return l10n?.providerAddressRequired ??
                  'يرجى إدخال عنوان الورشة/المقر';
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(
              Icons.info_outline,
              size: 16,
              color: AppColors.orangePrimary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n?.providerAutoFillHint ??
                    'اضغط على أيقونة الموقع لملء العنوان تلقائيًا، ويمكنك تعديله بعد ذلك',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _buildSpecializations(context, l10n),
        const SizedBox(height: 20),
        _buildServiceMode(context, l10n),
        if (supportScope != 'emergency') ...[
          const SizedBox(height: 20),
          _buildWorkplaceSection(context, l10n),
        ],
      ],
    );
  }

  Widget _buildOrgTypeSelector(AppLocalizations? l10n) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    Widget option({
      required String value,
      required IconData icon,
      required String title,
      required String desc,
    }) {
      final selected = orgType == value;
      return Expanded(
        child: Material(
          color: selected
              ? AppColors.orangePrimary.withValues(alpha: 0.10)
              : (isDark ? Colors.white : Colors.grey).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOrgTypeChanged(value),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? AppColors.orangePrimary
                      : Colors.transparent,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: selected
                            ? AppColors.orangePrimary
                            : secondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    desc,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 10.5,
                      height: 1.4,
                      color: secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.orgSignupTypeTitle ?? 'نوع الحساب',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option(
                value: 'individual',
                icon: Icons.person_rounded,
                title: l10n?.orgTypeIndividual ?? 'مزوّد فردي',
                desc:
                    l10n?.orgTypeIndividualDesc ??
                    'حساب فردي بوحدة واحدة، بدون انضمام سواقين.',
              ),
              const SizedBox(width: 10),
              option(
                value: 'company',
                icon: Icons.business_rounded,
                title: l10n?.orgTypeCompany ?? 'مؤسسة',
                desc:
                    l10n?.orgTypeCompanyDesc ??
                    'مؤسسة تدير عدة وحدات وسواقين ينضمون بكود.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSpecializations(BuildContext context, AppLocalizations? l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${l10n?.specialization ?? (isArabic ? 'التخصصات المتاحة' : 'Specializations')} *',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 8),
        SpecializationChipsWidget(
          selectedSpecializations: selectedSpecializations,
          isArabic: isArabic,
          onChanged: onSpecializationsChanged,
        ),
      ],
    );
  }

  Widget _buildServiceMode(BuildContext context, AppLocalizations? l10n) {
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.providerServiceModeTitle ??
              (isArabic ? 'طبيعة عملك' : 'Service Mode'),
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n?.providerServiceModeBody ?? '',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: (isDark ? Colors.white : Colors.grey).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              _buildScopeChip(
                labelKey: 'emergency',
                label:
                    l10n?.providerServiceModeEmergency ?? 'طوارئ فقط',
              ),
              _buildScopeChip(
                labelKey: 'on_site',
                label: l10n?.providerServiceModeOnSite ?? 'ورشة فقط',
              ),
              _buildScopeChip(
                labelKey: 'both',
                label: l10n?.providerServiceModeBoth ?? 'ورشة وطوارئ',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildScopeChip({required String labelKey, required String label}) {
    final selected = supportScope == labelKey;
    return Expanded(
      child: ChoiceChip(
        label: Center(
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        selected: selected,
        selectedColor: AppColors.orangePrimary,
        labelStyle: TextStyle(
          fontFamily: isArabic ? 'Cairo' : 'Poppins',
          color: selected ? Colors.white : null,
        ),
        onSelected: (val) {
          if (val) onSupportScopeChanged(labelKey);
        },
      ),
    );
  }

  Widget _buildWorkplaceSection(
    BuildContext context,
    AppLocalizations? l10n,
  ) {
    final selected = workplace != null;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final address = workplace?.address;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n?.providerWorkplaceTitle ??
              (isArabic ? 'موقع الورشة' : 'Workshop location'),
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n?.providerWorkplaceBody ?? '',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: selected
              ? AppColors.orangePrimary.withValues(alpha: 0.1)
              : (isDark ? Colors.white : Colors.grey).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPickWorkplace,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.check_circle_rounded : Icons.map_outlined,
                    color: AppColors.orangePrimary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected
                              ? (l10n?.providerWorkplaceChange ??
                                  'تغيير موقع الورشة')
                              : (l10n?.providerWorkplacePick ??
                                  'حدد موقع الورشة على الخريطة'),
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        ),
                        if (address != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11.5,
                              height: 1.4,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    isRtl
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

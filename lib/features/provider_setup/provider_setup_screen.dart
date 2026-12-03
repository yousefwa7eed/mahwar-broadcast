import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/auth/national_id_utils.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/constants/app_colors.dart';
import '../../core/errors/rpc_error_translator.dart';
import '../../core/models/vehicle_catalog.dart';
import '../../core/models/vehicle_selection.dart';
import '../../core/services/app_messenger.dart';
import '../../core/services/location_service.dart';
import '../../core/settings/app_settings_cubit.dart';
import '../../core/widgets/workplace_map_picker.dart';
import '../../l10n/app_localizations.dart';
import '../auth/widgets/provider_signup/provider_business_section.dart';
import '../auth/widgets/provider_signup/provider_signup_controllers.dart';
import '../auth/widgets/provider_signup/provider_work_mode_section.dart';
import '../auth/widgets/provider_signup/signup_form_style.dart';
import '../vehicles/vehicle_picker_screen.dart';
import 'provider_setup_rpc.dart';

/// استكمال بيانات المزوّد المحوَّل من لوحة الإدارة.
///
/// الحساب موجود وجلساته سارية وبياناته الأساسية (الاسم والهاتف والرقم
/// القومي) محفوظة، فلا يُطلب منه إدخالها من جديد — فقط ما ينقص ليعمل
/// كمزوّد: الورشة والموقع والخدمات وطريقة العمل. الإرسال ينشئ صف providers
/// والوحدة والتخصصات في معاملة واحدة على الخادم ثم يطفئ علم الإعداد.
class ProviderSetupScreen extends StatefulWidget {
  const ProviderSetupScreen({super.key});

  @override
  State<ProviderSetupScreen> createState() => _ProviderSetupScreenState();
}

class _ProviderSetupScreenState extends State<ProviderSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = ProviderSignupControllers();

  List<String> _selectedSpecializations = const <String>[];
  String _supportScope = 'both'; // 'emergency' | 'on_site' | 'both'
  String _orgType = 'individual'; // 'individual' | 'company'
  String? _workMode;
  VehicleSelection? _serviceVehicle;
  WorkplaceLocation? _workplace;
  bool _isLoading = false;
  bool _isLocating = false;
  bool _prefilled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final state = context.read<ProfileCubit>().state;
    if (state is ProfileLoaded) {
      _controllers.name.text = state.profile.fullName;
      _controllers.phone.text = state.profile.phoneNumber ?? '';
      _controllers.nationalId.text = state.profile.nationalId ?? '';
    }
  }

  @override
  void dispose() {
    _controllers.dispose();
    super.dispose();
  }

  bool get _hasStoredNationalId =>
      _controllers.nationalId.text.trim().isNotEmpty;

  Future<void> _pickWorkplace() async {
    final result = await showWorkplaceMapPicker(
      context,
      initialLatitude: _workplace?.latitude,
      initialLongitude: _workplace?.longitude,
    );
    if (result != null && mounted) setState(() => _workplace = result);
  }

  /// موقع الجهاز الحالي كبداية لموقع الورشة، ثم يمكن تعديله على الخريطة.
  Future<void> _pickCurrentLocation() async {
    setState(() => _isLocating = true);
    final l10n = AppLocalizations.of(context);
    try {
      final position = await LocationService.instance.getCurrentPosition(
        forceRefresh: true,
      );
      if (position == null) {
        if (mounted) {
          AppMessenger.showToast(
            context,
            l10n?.providerLocationDetectFailed ?? 'تعذّر تحديد الموقع الحالي',
            background: AppColors.error,
          );
        }
        return;
      }
      if (!mounted) return;
      final localeId = Localizations.localeOf(context).languageCode;
      final address = await LocationService.instance.getAddressForLocation(
        position.latitude,
        position.longitude,
        localeId: localeId,
      );
      if (!mounted) return;
      setState(() {
        _workplace = WorkplaceLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          address: address.isEmpty ? null : address,
        );
        if (address.isNotEmpty) _controllers.address.text = address;
      });
    } catch (_) {
      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.providerLocationDetectFailed ?? 'تعذّر تحديد الموقع الحالي',
          background: AppColors.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<void> _pickVehicle() async {
    final selection = await Navigator.of(context).push<VehicleSelection>(
      MaterialPageRoute(
        builder: (_) => VehiclePickerScreen(library: VehicleLibrary.service),
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _serviceVehicle = selection);
  }

  void _toast(String message, {bool error = true}) {
    AppMessenger.showToast(
      context,
      message,
      background: error ? AppColors.error : AppColors.orangePrimary,
    );
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    final l10n = AppLocalizations.of(context);

    if (!_formKey.currentState!.validate()) return;
    if (_orgType == 'individual' && _workMode == null) {
      _toast(
        l10n?.providerWorkModeRequired ??
            'حدد طريقة عملك الأول عشان نكمل التسجيل.',
      );
      return;
    }
    if (_workMode == ProviderWorkModeSection.ownVehicle &&
        _serviceVehicle == null) {
      _toast(
        l10n?.providerServiceVehicleRequired ??
            'اختر عربية الخدمة من المكتبة، أو غيّر طريقة عملك.',
      );
      return;
    }
    if (_workplace == null) {
      _toast(
        l10n?.providerWorkplaceRequired ??
            'حدد موقع ورشتك على الخريطة أولًا (مطلوب لو بتقدم خدمة من الورشة).',
      );
      return;
    }
    if (_selectedSpecializations.isEmpty) {
      _toast(
        l10n?.providerSelectSpecPrompt ?? 'يرجى اختيار تخصص واحد على الأقل',
      );
      return;
    }

    final effectiveScope = _workMode == ProviderWorkModeSection.workshopOnly
        ? 'on_site'
        : _supportScope;
    final vehicle = _workMode == ProviderWorkModeSection.ownVehicle
        ? _serviceVehicle
        : null;

    setState(() => _isLoading = true);
    try {
      await Supabase.instance.client.rpc(
        'complete_provider_setup',
        params: buildCompleteProviderSetupParams(
          orgType: _orgType,
          workshopName: _controllers.workshop.text.trim(),
          address: _controllers.address.text.trim(),
          latitude: _workplace!.latitude,
          longitude: _workplace!.longitude,
          supportScope: effectiveScope,
          workMode: _orgType == 'company' ? null : _workMode,
          specializations: List<String>.from(_selectedSpecializations),
          vehicleMake: vehicle?.brand.nameAr,
          vehicleModel: vehicle?.model.nameAr,
          vehicleYear: vehicle?.modelYear,
          vehiclePlate: vehicle == null || vehicle.plateNumber.isEmpty
              ? null
              : vehicle.plateNumber,
          vehicleColor: vehicle?.color?.nameAr,
          commercialRegNo: _orgType == 'company'
              ? _controllers.commercialReg.text.trim()
              : null,
          nationalId: NationalIdUtils.normalize(
            _controllers.nationalId.text.trim(),
          ),
        ),
      );
      if (!mounted) return;

      // إعادة جلب البروفايل تطفئ علم الإعداد محليًا، فتمر بوابة التوجيه
      // إلى رئيسية المزوّد مباشرة.
      await context.read<ProfileCubit>().loadProfile(silent: true);
      if (!mounted) return;
      _toast(
        l10n?.providerSetupSuccess ??
            'تم إكمال بيانات المزوّد. حسابك جاهز — فعّل «متاح» عشان تستقبل الطلبات.',
        error: false,
      );
      context.go('/home/provider');
    } catch (error) {
      if (!mounted) return;
      _toast(RpcErrorTranslator.translate(error, l10n));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic = context.watch<AppSettingsCubit>().state.locale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Scaffold(
      backgroundColor:
          isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          l10n?.providerSetupTitle ?? 'إكمال بيانات المزوّد',
          style: TextStyle(
            fontFamily: isArabic ? 'Zain' : 'Poppins',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: primaryText,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              Text(
                l10n?.providerSetupSubtitle ??
                    'حسابك اتحوّل لمقدم خدمة. بياناتك الأساسية محفوظة — كمّل بيانات الورشة والخدمة عشان تبدأ تستقبل طلبات.',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 13,
                  height: 1.7,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 16),
              SignupSectionCard(
                title: l10n?.providerSetupBasicDataTitle ?? 'بياناتك الأساسية',
                icon: Icons.badge_outlined,
                isDark: isDark,
                isArabic: isArabic,
                children: [
                  _ReadOnlyRow(
                    icon: Icons.person_outline_rounded,
                    label:
                        l10n?.providerSetupFullNameLabel ?? 'الاسم بالكامل',
                    value: _controllers.name.text,
                    isDark: isDark,
                    isArabic: isArabic,
                  ),
                  const SizedBox(height: 10),
                  _ReadOnlyRow(
                    icon: Icons.phone_iphone_rounded,
                    label: l10n?.providerSetupPhoneLabel ?? 'رقم الهاتف',
                    value: _controllers.phone.text,
                    isDark: isDark,
                    isArabic: isArabic,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _controllers.nationalId,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    readOnly: _hasStoredNationalId,
                    decoration: signupInputDecoration(
                      label: l10n?.nationalId ?? 'الرقم القومي',
                      icon: Icons.credit_card_outlined,
                      isDark: isDark,
                      helperText: _hasStoredNationalId
                          ? (l10n?.providerSetupNationalIdLocked ??
                              'مسجّل في حسابك — للتغيير من البيانات الشخصية')
                          : (l10n?.providerSetupNationalIdRequired ??
                              'مطلوب لإكمال حساب المزوّد'),
                    ),
                    validator: (value) {
                      if (_hasStoredNationalId) return null;
                      final normalized =
                          NationalIdUtils.normalize(value ?? '');
                      if (!NationalIdUtils.isValid(normalized)) {
                        return l10n?.signupMissingNationalId ??
                            'من فضلك أدخل الرقم القومي';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ProviderBusinessSection(
                controllers: _controllers,
                isArabic: isArabic,
                isDark: isDark,
                isLocating: _isLocating,
                selectedSpecializations: _selectedSpecializations,
                onSpecializationsChanged: (updated) {
                  setState(() => _selectedSpecializations = updated);
                },
                supportScope: _supportScope,
                onSupportScopeChanged: (scope) {
                  setState(() => _supportScope = scope);
                },
                workplace: _workplace,
                onPickWorkplace: _pickWorkplace,
                onPickCurrentLocation: _pickCurrentLocation,
                orgType: _orgType,
                onOrgTypeChanged: (value) {
                  setState(() {
                    _orgType = value;
                    if (value == 'company') {
                      _workMode = null;
                      _serviceVehicle = null;
                      _supportScope = 'both';
                    }
                  });
                },
              ),
              const SizedBox(height: 16),
              if (_orgType != 'company')
                ProviderWorkModeSection(
                  controllers: _controllers,
                  isArabic: isArabic,
                  isDark: isDark,
                  workMode: _workMode,
                  selection: _serviceVehicle,
                  onWorkModeChanged: (value) {
                    setState(() {
                      _workMode = value;
                      if (value == ProviderWorkModeSection.workshopOnly) {
                        _supportScope = 'on_site';
                      }
                      if (value != ProviderWorkModeSection.ownVehicle) {
                        _serviceVehicle = null;
                      }
                    });
                  },
                  onPickVehicle: _pickVehicle,
                )
              else
                ProviderOrgUnitsNotice(isArabic: isArabic, isDark: isDark),
              const SizedBox(height: 16),
              Text(
                l10n?.providerSetupTermsNote ??
                    'الموافقة على الشروط والأحكام مسجّلة من تسجيل الحساب.',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 12,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.4,
                          ),
                        )
                      : Text(
                          l10n?.providerSetupStart ?? 'ابدأ التشغيل',
                          style: TextStyle(
                            fontFamily: isArabic ? 'Cairo' : 'Poppins',
                            fontSize: 16,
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
}

class _ReadOnlyRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool isDark;
  final bool isArabic;

  const _ReadOnlyRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.isDark,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.orangePrimary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 11,
                  color: secondary,
                ),
              ),
              Text(
                value.isEmpty ? '—' : value,
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ],
          ),
        ),
        Icon(Icons.lock_outline_rounded, size: 15, color: secondary),
      ],
    );
  }
}

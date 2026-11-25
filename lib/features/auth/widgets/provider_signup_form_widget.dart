import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../../core/auth/auth_cubit.dart';
import '../../../core/auth/national_id_utils.dart';
import '../../../core/auth/phone_utils.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/vehicle_catalog.dart';
import '../../../core/models/vehicle_selection.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/pending_workplace_store.dart';
import '../../../core/settings/app_settings_cubit.dart';
import '../../../core/widgets/loading_form_lock.dart';
import '../../../core/widgets/workplace_map_picker.dart';
import '../../../l10n/app_localizations.dart';
import '../../vehicles/vehicle_picker_screen.dart';
import 'provider_signup/provider_business_section.dart';
import 'provider_signup/provider_personal_section.dart';
import 'provider_signup/provider_security_section.dart';
import 'provider_signup/provider_signup_controllers.dart';
import 'provider_signup/provider_work_mode_section.dart';

class ProviderSignupFormWidget extends StatefulWidget {
  const ProviderSignupFormWidget({super.key});

  @override
  State<ProviderSignupFormWidget> createState() =>
      _ProviderSignupFormWidgetState();
}

class _ProviderSignupFormWidgetState extends State<ProviderSignupFormWidget> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = ProviderSignupControllers();

  List<String> _selectedSpecializations = ['crane'];
  String _supportScope = 'both'; // 'emergency', 'on_site', 'both'
  String _orgType = 'individual'; // 'individual' أو 'company'

  /// إقرار طريقة العمل للمزوّد الفردي: own_vehicle | rental | workshop_only.
  /// null = لم يُجب بعد، والتسجيل لا يمضي بدون إقرار.
  String? _workMode;
  VehicleSelection? _serviceVehicle;
  bool _agreedToTerms = false;
  bool _isLoading = false;
  bool _isLocating = false;
  double? _latitude;
  double? _longitude;
  WorkplaceLocation? _workplace;

  @override
  void dispose() {
    _controllers.dispose();
    super.dispose();
  }

  /// يطلب صلاحية الموقع من نظام التشغيل، ويجلب الإحداثيات الحالية للجهاز،
  /// ثم يحوّل الإحداثيات إلى عنوان نصي مكتوب تلقائيًا في حقل العنوان.
  /// يظل الحقل قابلاً للتعديل اليدوي (يمكن للمزوّد تصحيح العنوان بعد الملء التلقائي).
  Future<void> _pickCurrentLocation() async {
    setState(() => _isLocating = true);

    final l10n = AppLocalizations.of(context);

    void showMessage(String message, {Color background = Colors.red}) {
      if (!mounted) return;
      AppMessenger.showToast(
        context,
        message,
        background: background == Colors.red ? AppColors.error : background,
      );
    }

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() => _isLocating = false);
        showMessage(
          l10n?.providerEnableLocationService ??
              'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك',
        );
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _isLocating = false);
          showMessage(
            l10n?.providerLocationDenied ?? 'تم رفض إذن الوصول للموقع',
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() => _isLocating = false);
        showMessage(
          l10n?.providerLocationDeniedForever ??
              'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق',
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });

      // عنوان بأسماء يفهمها المستخدم من الجيوكودينغ — بلا إحداثيات خام في
      // حقل العنوان (لا تُحفظ أرقام/رموز في بيانات الورشة).
      if (!mounted) return;
      final localeId = Localizations.localeOf(context).languageCode;
      final addressText = await LocationService.instance.getAddressForLocation(
        position.latitude,
        position.longitude,
        localeId: localeId,
      );

      setState(() => _isLocating = false);

      if (mounted) {
        if (addressText.isNotEmpty) {
          _controllers.address.text = addressText;
          showMessage(
            l10n?.providerLocationFilled ??
                'تم تحديد موقعك وكتابة العنوان، يمكنك تعديله يدويًا',
            background: AppColors.orangePrimary,
          );
        } else {
          showMessage(
            l10n?.providerAddressHint ??
                'حدد موقعك تلقائيًا أو اكتب العنوان يدويًا',
          );
        }
      }
    } catch (e) {
      setState(() => _isLocating = false);
      showMessage(
        l10n?.providerLocationDetectFailed ?? 'تعذّر تحديد الموقع الحالي',
      );
    }
  }

  /// يفتح خريطة اختيار موقع الورشة. النتيجة تُحفظ مع الإرسال (ليس هنا) لأن
  /// حساب المزوّد لم يُنشأ بعد.
  Future<void> _pickWorkplace() async {
    final result = await showWorkplaceMapPicker(
      context,
      initialLatitude: _workplace?.latitude,
      initialLongitude: _workplace?.longitude,
    );
    if (result != null && mounted) setState(() => _workplace = result);
  }

  /// يفتح معالج سيارات الخدمة (نفس معالج العميل لكن مكتبة المزوّدين).
  Future<void> _pickVehicle() async {
    final selection = await Navigator.of(context).push<VehicleSelection>(
      MaterialPageRoute(
        builder: (_) =>
            VehiclePickerScreen(library: VehicleLibrary.service),
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _serviceVehicle = selection);
  }

  void _submitForm() {
    if (!_formKey.currentState!.validate()) return;

    final l10n = AppLocalizations.of(context);

    if (_orgType == 'individual' && _workMode == null) {
      AppMessenger.showToast(
        context,
        l10n?.providerWorkModeRequired ??
            'حدد طريقة عملك الأول عشان نكمل التسجيل.',
        background: AppColors.error,
      );
      return;
    }

    if (_workMode == ProviderWorkModeSection.ownVehicle &&
        _serviceVehicle == null) {
      AppMessenger.showToast(
        context,
        l10n?.providerServiceVehicleRequired ??
            'اختر عربية الخدمة من المكتبة، أو غيّر طريقة عملك.',
        background: AppColors.error,
      );
      return;
    }

    // «ورشة بدون عربية» مقفولة على الخدمة من الموقع، فلا طلبات طوارئ.
    final effectiveScope = _workMode == ProviderWorkModeSection.workshopOnly
        ? 'on_site'
        : _supportScope;

    // الورشة تُعرض على خريطة الخدمات بموقعها — مزوّد الطوارئ وحده بلا موقع ثابت.
    if (effectiveScope != 'emergency' && _workplace == null) {
      AppMessenger.showToast(
        context,
        l10n?.providerWorkplaceRequired ??
            'حدد موقع ورشتك على الخريطة أولًا (مطلوب لو بتقدم خدمة من الورشة).',
        background: AppColors.error,
      );
      return;
    }

    if (_selectedSpecializations.isEmpty) {
      AppMessenger.showToast(
        context,
        l10n?.providerSelectSpecPrompt ?? 'يرجى اختيار تخصص واحد على الأقل',
        background: AppColors.error,
      );
      return;
    }

    if (!_agreedToTerms) {
      AppMessenger.showToast(
        context,
        l10n?.providerAgreeTermsPrompt ??
            'يجب الموافقة على الشروط والأحكام وميثاق الخدمة',
        background: AppColors.error,
      );
      return;
    }

    setState(() => _isLoading = true);

    final normalizedPhone = PhoneUtils.normalize(
      _controllers.phone.text.trim(),
    );

    // اختيار السيارة من المكتبة يُختزل إلى نفس مفاتيح metadata القديمة
    // (has_vehicle / vehicle_*) كي لا يتغيّر مُشغّل handle_new_user.
    final vehicle = _workMode == ProviderWorkModeSection.ownVehicle
        ? _serviceVehicle
        : null;

    // التسجيل لا يملك جلسة بعد؛ نحفظ موقع الورشة محلياً وتطبّقه لوحة المزوّد
    // عبر `set_provider_workplace` أول فتح لها بنفس الرقم. مزوّد الطوارئ وحده
    // لا يُحفظ له شيء حتى لا يُطبَّق موقع قديم لو غيّر نطاقه لاحقاً.
    final workplace = _workplace;
    if (workplace != null && effectiveScope != 'emergency') {
      PendingWorkplaceStore.instance.save(
        phone: normalizedPhone,
        latitude: workplace.latitude,
        longitude: workplace.longitude,
        address: workplace.address,
      );
    }

    context.read<AuthCubit>().signUp(
      // الهاتف هو هوية الحساب؛ البريد الداخلي مشتق منه فقط.
      email: '$normalizedPhone@mahwar.app',
      password: _controllers.password.text,
      fullName: _controllers.name.text.trim(),
      phoneNumber: normalizedPhone,
      role: 'provider',
      nationalId: NationalIdUtils.normalize(
        _controllers.nationalId.text.trim(),
      ),
      workshopName: _controllers.workshop.text.trim(),
      address: _controllers.address.text.trim(),
      // الخادم يرفض مزوّدًا بلا إحداثيات؛ اختيار الورشة من الخريطة يُحفظ في
      // `_workplace` وحده (بدأب زر «موقعي» منفصل)، فيلزم تمريره هنا.
      latitude: workplace?.latitude ?? _latitude,
      longitude: workplace?.longitude ?? _longitude,
      supportScope: effectiveScope,
      hasVehicle: _orgType == 'company'
          ? false
          : _workMode == ProviderWorkModeSection.ownVehicle,
      workMode: _orgType == 'company' ? null : _workMode,
      vehicleSpecs: vehicle != null
          ? _controllers.vehicleSpecs.text.trim()
          : null,
      vehicleMake: vehicle?.brand.nameAr,
      vehicleModel: vehicle?.model.nameAr,
      vehicleYear: vehicle?.modelYear,
      vehiclePlate: vehicle == null || vehicle.plateNumber.isEmpty
          ? null
          : vehicle.plateNumber,
      vehicleColor: vehicle?.color?.nameAr,
      specializations: List<String>.from(_selectedSpecializations),
      orgType: _orgType,
      commercialRegNo: _orgType == 'company'
          ? _controllers.commercialReg.text.trim()
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isArabic =
        context.watch<AppSettingsCubit>().state.locale.languageCode == 'ar';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLoading =
        _isLoading || context.watch<AuthCubit>().state is AuthLoading;

    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (previous, current) =>
          current is AuthError && previous is! AuthError && _isLoading,
      listener: (context, state) => setState(() => _isLoading = false),
      child: LoadingFormLock(
        loading: isLoading,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProviderPersonalSection(
                controllers: _controllers,
                isArabic: isArabic,
                isDark: isDark,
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
                    // مركبات المؤسسة تُدار من لوحة الوحدات، لا من حساب المالك.
                    if (value == 'company') {
                      _workMode = null;
                      _serviceVehicle = null;
                      _supportScope = 'both';
                    }
                  });
                },
              ),
              // المؤسسة لا تربط سيارة بحسابها: كل وحدة تحمل مركبتها من لوحة
              // المؤسسة، والخادم يفرض has_vehicle=false لحسابات المؤسسات.
              if (_orgType != 'company') ...[
                const SizedBox(height: 16),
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
                ),
              ] else ...[
                const SizedBox(height: 16),
                ProviderOrgUnitsNotice(isArabic: isArabic, isDark: isDark),
              ],
              const SizedBox(height: 16),
              ProviderSecuritySection(
                controllers: _controllers,
                isArabic: isArabic,
                isDark: isDark,
              ),
              const SizedBox(height: 16),
              _buildTermsCard(l10n, isArabic, isDark),
              const SizedBox(height: 24),
              _buildSubmitButton(l10n, isArabic, isLoading),
              const SizedBox(height: 20),
              _buildLoginRow(l10n, isArabic),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTermsCard(
    AppLocalizations? l10n,
    bool isArabic,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: _agreedToTerms,
            activeColor: AppColors.orangePrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            onChanged: (value) {
              setState(() => _agreedToTerms = value ?? false);
            },
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _agreedToTerms = !_agreedToTerms),
              child: Text(
                l10n?.agreeToTerms ??
                    (isArabic
                        ? 'أوافق على الشروط والأحكام وميثاق مزودي الخدمة'
                        : 'I agree to Terms & Conditions and Service Provider Charter'),
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 13,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton(
    AppLocalizations? l10n,
    bool isArabic,
    bool isLoading,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.orangePrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: isLoading ? null : _submitForm,
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.4,
                ),
              )
            : Text(
                l10n?.signup ?? 'إنشاء حساب جديد',
                style: TextStyle(
                  fontFamily: isArabic ? 'Cairo' : 'Poppins',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildLoginRow(AppLocalizations? l10n, bool isArabic) {
    // Wrap لا Row: النص والزر يلتفّان بدل الفيض على الشاشات الضيقة
    // أو عند تكبير خط النظام.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          l10n?.alreadyHaveAccount ?? 'لديك حساب بالفعل؟',
          style: TextStyle(
            fontFamily: isArabic ? 'Cairo' : 'Poppins',
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
        TextButton(
          onPressed: () => context.go('/login?role=provider'),
          child: Text(
            l10n?.login ?? (isArabic ? 'تسجيل الدخول' : 'Login'),
            style: TextStyle(
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.orangePrimary,
            ),
          ),
        ),
      ],
    );
  }
}

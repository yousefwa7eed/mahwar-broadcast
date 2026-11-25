import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/models/provider_model.dart';
import '../../../core/services/app_messenger.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/provider_location_write.dart';
import '../../../core/utils/distance.dart';
import '../../../core/widgets/workplace_map_picker.dart';
import '../../../l10n/app_localizations.dart';
import 'org_section_card.dart';

/// بيانات الورشة داخل صفحة «ورشتي»: الاسم والعنوان ونطاق الدعم وموقعها على
/// الخريطة وسيارة الخدمة — تُحفظ مباشرة من نفس الصفحة (نفس مسار شاشة
/// بيانات الورشة السابقة: update على providers ثم `set_provider_workplace`).
class WorkshopInfoCard extends StatefulWidget {
  final bool isDark;
  final VoidCallback onChanged;

  const WorkshopInfoCard({
    super.key,
    required this.isDark,
    required this.onChanged,
  });

  @override
  State<WorkshopInfoCard> createState() => _WorkshopInfoCardState();
}

class _WorkshopInfoCardState extends State<WorkshopInfoCard> {
  final SupabaseClient _client = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();

  final _workshopController = TextEditingController();
  final _addressController = TextEditingController();
  final _vehicleSpecsController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isLocating = false;

  SupportScope _supportScope = SupportScope.both;
  bool _hasServiceVehicle = false;
  double _latitude = 0;
  double _longitude = 0;

  WorkplaceLocation? _workplace;
  DateTime? _locationUpdatedAt;
  double? _locationAccuracy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _workshopController.dispose();
    _addressController.dispose();
    _vehicleSpecsController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await _client
          .from('providers')
          .select(
            'workshop_name, address, latitude, longitude, location_updated_at, '
            'location_accuracy, support_scope, has_vehicle, vehicle_specs, '
            'workplace_lat, workplace_lng, workplace_address',
          )
          .eq('id', userId)
          .maybeSingle();

      if (response != null && mounted) {
        _workshopController.text = response['workshop_name'] ?? '';
        _addressController.text = response['address'] ?? '';
        _vehicleSpecsController.text = response['vehicle_specs'] ?? '';
        _latitude = (response['latitude'] as num?)?.toDouble() ?? 0;
        _longitude = (response['longitude'] as num?)?.toDouble() ?? 0;
        final workplaceLat = (response['workplace_lat'] as num?)?.toDouble();
        final workplaceLng = (response['workplace_lng'] as num?)?.toDouble();
        if (workplaceLat != null && workplaceLng != null) {
          _workplace = WorkplaceLocation(
            latitude: workplaceLat,
            longitude: workplaceLng,
            address: response['workplace_address'] as String?,
          );
        }
        _locationUpdatedAt = DateTime.tryParse(
          response['location_updated_at'] as String? ?? '',
        )?.toUtc();
        _locationAccuracy = (response['location_accuracy'] as num?)?.toDouble();
        _hasServiceVehicle = response['has_vehicle'] == true;

        final scope = response['support_scope'] as String?;
        if (scope == 'emergency') {
          _supportScope = SupportScope.emergency;
        } else if (scope == 'on_site') {
          _supportScope = SupportScope.onSite;
        } else {
          _supportScope = SupportScope.both;
        }
      }
    } catch (e) {
      debugPrint('[WorkshopInfoCard] load failed: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickCurrentLocation() async {
    setState(() => _isLocating = true);

    final localeId = Localizations.localeOf(context).languageCode;
    final position = await LocationService.instance.getCurrentPosition(
      forceRefresh: true,
    );
    if (position != null) {
      final now = DateTime.now().toUtc();
      final movedMeters = distanceMeters(
        _latitude,
        _longitude,
        position.latitude,
        position.longitude,
      );
      final decision = decideLocationWrite(
        storedUpdatedAt: _locationUpdatedAt,
        storedAccuracy: _locationAccuracy,
        newAccuracy: position.accuracy,
        movedMeters: movedMeters,
        now: now,
      );
      if (decision.shouldWrite) {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationUpdatedAt = now;
        _locationAccuracy = position.accuracy;
      }
    }

    final address = await LocationService.instance.getCurrentAddress(
      forceRefresh: false,
      localeId: localeId,
    );

    if (mounted) {
      setState(() {
        if (address != null && address.isNotEmpty) {
          _addressController.text = address;
        }
        _isLocating = false;
      });
    }
  }

  Future<void> _pickWorkplace() async {
    final result = await showWorkplaceMapPicker(
      context,
      initialLatitude:
          _workplace?.latitude ?? (_latitude != 0 ? _latitude : null),
      initialLongitude:
          _workplace?.longitude ?? (_longitude != 0 ? _longitude : null),
    );
    if (result != null && mounted) setState(() => _workplace = result);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final l10n = AppLocalizations.of(context);

    if (_supportScope != SupportScope.emergency && _workplace == null) {
      AppMessenger.showToast(
        context,
        l10n?.providerWorkplaceRequired ??
            'حدد موقع ورشتك على الخريطة أولًا (مطلوب لو بتقدم خدمة من الورشة).',
        background: AppColors.error,
      );
      return;
    }

    setState(() => _isSaving = true);

    final scopeValue = switch (_supportScope) {
      SupportScope.emergency => 'emergency',
      SupportScope.onSite => 'on_site',
      SupportScope.both => 'both',
    };

    final vehicleSpecs = _hasServiceVehicle
        ? _vehicleSpecsController.text.trim()
        : null;

    try {
      await _client
          .from('providers')
          .update({
            'workshop_name': _workshopController.text.trim(),
            'address': _addressController.text.trim(),
            'latitude': _latitude,
            'longitude': _longitude,
            'location_updated_at': _locationUpdatedAt?.toIso8601String(),
            'location_accuracy': _locationAccuracy,
            'support_scope': scopeValue,
            'has_vehicle': _hasServiceVehicle,
            'vehicle_specs': vehicleSpecs,
          })
          .eq('id', userId);

      final workplace = _workplace;
      if (_supportScope != SupportScope.emergency && workplace != null) {
        await _client.rpc(
          'set_provider_workplace',
          params: {
            'p_lat': workplace.latitude,
            'p_lng': workplace.longitude,
            'p_address': workplace.address,
          },
        );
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = widget.isDark;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return OrgSectionCard(
      isDark: isDark,
      children: [
        OrgSectionHeader(
          icon: Icons.storefront_outlined,
          title: l10n?.workshopInfo ?? 'بيانات الورشة',
        ),
        const SizedBox(height: 14),
        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(
                color: AppColors.orangePrimary,
                strokeWidth: 2.5,
              ),
            ),
          )
        else
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildField(
                  controller: _workshopController,
                  label: l10n?.workshopName ?? 'اسم الورشة / التوكيل',
                  icon: Icons.storefront_rounded,
                  isDark: isDark,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return l10n?.workshopNameRequired ?? 'اسم الورشة مطلوب';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                _buildField(
                  controller: _addressController,
                  label: l10n?.address ?? 'العنوان التفصيلي',
                  icon: Icons.location_on_outlined,
                  isDark: isDark,
                  maxLines: 2,
                  keyboardType: TextInputType.streetAddress,
                  hintText:
                      l10n?.providerAddressHint ??
                      'حدد موقعك تلقائيًا أو اكتب العنوان يدويًا',
                  suffixIcon: _isLocating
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
                          onPressed: _pickCurrentLocation,
                        ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return l10n?.workshopAddressRequired ??
                          'يرجى إدخال عنوان الورشة';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  l10n?.supportScope ??
                      (isArabic ? 'نطاق تقديم الخدمة' : 'Support Scope'),
                  style: TextStyle(
                    fontFamily: isArabic ? 'Cairo' : 'Poppins',
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildScopeChip(
                      label: l10n?.providerScopeRoadside ?? 'طوارئ الطريق',
                      selected: _supportScope == SupportScope.emergency,
                      onSelected: () => setState(
                        () => _supportScope = SupportScope.emergency,
                      ),
                      isDark: isDark,
                      isArabic: isArabic,
                    ),
                    const SizedBox(width: 6),
                    _buildScopeChip(
                      label: l10n?.providerScopeOnSite ?? 'في الورشة',
                      selected: _supportScope == SupportScope.onSite,
                      onSelected: () => setState(
                        () => _supportScope = SupportScope.onSite,
                      ),
                      isDark: isDark,
                      isArabic: isArabic,
                    ),
                    const SizedBox(width: 6),
                    _buildScopeChip(
                      label: l10n?.supportScopeBoth ?? 'كلاهما',
                      selected: _supportScope == SupportScope.both,
                      onSelected: () => setState(
                        () => _supportScope = SupportScope.both,
                      ),
                      isDark: isDark,
                      isArabic: isArabic,
                    ),
                  ],
                ),
                if (_supportScope != SupportScope.emergency) ...[
                  const SizedBox(height: 14),
                  _buildWorkplaceTile(isDark, isArabic, l10n),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.fire_truck_outlined,
                      size: 20,
                      color: AppColors.orangePrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n?.hasVehicle ??
                            (isArabic
                                ? 'هل لديك سيارة خدمة مجهزة؟'
                                : 'Has Service Vehicle?'),
                        style: TextStyle(
                          fontFamily: isArabic ? 'Cairo' : 'Poppins',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    Switch(
                      value: _hasServiceVehicle,
                      activeTrackColor: AppColors.orangePrimary,
                      onChanged: (val) =>
                          setState(() => _hasServiceVehicle = val),
                    ),
                  ],
                ),
                if (_hasServiceVehicle) ...[
                  const SizedBox(height: 10),
                  _buildField(
                    controller: _vehicleSpecsController,
                    label:
                        l10n?.vehicleSpecs ??
                        (isArabic ? 'مواصفات السيارة' : 'Vehicle Specs'),
                    icon: Icons.minor_crash_outlined,
                    isDark: isDark,
                    hintText:
                        l10n?.vehicleSpecsHintEquipped ??
                        'مثال: ونش هيدروليك، سيارة مجهزة',
                  ),
                ],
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
            ),
          ),
      ],
    );
  }

  Widget _buildScopeChip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
    required bool isDark,
    required bool isArabic,
  }) {
    return Expanded(
      child: ChoiceChip(
        label: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              color: selected ? Colors.white : null,
            ),
          ),
        ),
        selected: selected,
        selectedColor: AppColors.orangePrimary,
        backgroundColor: Colors.transparent,
        onSelected: (_) => onSelected(),
      ),
    );
  }

  Widget _buildWorkplaceTile(
    bool isDark,
    bool isArabic,
    AppLocalizations? l10n,
  ) {
    final workplace = _workplace;
    final selected = workplace != null;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Material(
      color: selected
          ? AppColors.orangePrimary.withValues(alpha: 0.1)
          : (isDark
                ? AppColors.darkBackground
                : Colors.grey.withValues(alpha: 0.08)),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _pickWorkplace,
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
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                    if (selected && (workplace.address ?? '').isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        workplace.address!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          height: 1.4,
                          color: secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                isRtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                color: secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hintText,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: 14,
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13),
        hintText: hintText,
        hintStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 12,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
        prefixIcon: Icon(icon, color: AppColors.orangePrimary, size: 20),
        suffixIcon: suffixIcon,
        isDense: true,
        filled: true,
        fillColor: isDark ? AppColors.darkBackground : AppColors.lightCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(
            color: AppColors.orangePrimary,
            width: 2,
          ),
        ),
      ),
      validator: validator,
    );
  }
}

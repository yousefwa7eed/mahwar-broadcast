import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/models/vehicle_catalog.dart';
import '../../core/models/vehicle_selection.dart';
import '../../core/services/vehicle_catalog_service.dart';
import '../../core/utils/plate_utils.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/egyptian_plate.dart';
import '../../l10n/app_localizations.dart';
import '../../core/services/app_messenger.dart';

part 'widgets/picker_chrome.dart';
part 'widgets/picker_shared.dart';
part 'widgets/brand_step.dart';
part 'widgets/model_step.dart';
part 'widgets/year_step.dart';
part 'widgets/trim_step.dart';
part 'widgets/color_step.dart';
part 'widgets/plate_step.dart';
part 'widgets/review_step.dart';

/// معالج اختيار سيارة كامل من الكتالوج.
///
/// يُرجع [VehicleSelection] عبر `Navigator.pop`. يُستخدم في التسجيل وفي
/// إضافة/تعديل سيارة من الملف الشخصي.
class VehiclePickerScreen extends StatefulWidget {
  const VehiclePickerScreen({
    super.key,
    this.initial,
    this.library = VehicleLibrary.passenger,
  });

  final VehicleSelection? initial;

  /// المكتبة المعروضة: ملاكي (الافتراضي) أو سيارات خدمة للمزوّد.
  final VehicleLibrary library;

  @override
  State<VehiclePickerScreen> createState() => _VehiclePickerScreenState();
}

class _VehiclePickerScreenState extends State<VehiclePickerScreen> {
  static const int _stepCount = 7;
  static const int _reviewStep = _stepCount - 1;

  final TextEditingController _digitsController = TextEditingController();

  VehicleCatalog? _catalog;
  /// ماركات المكتبة المختارة بعد استبعاد موديلات المكتبة الأخرى.
  List<VehicleBrand> _brands = const [];
  Object? _loadError;
  bool _isLoading = true;

  int _step = 0;

  /// عند التعديل من صفحة المراجعة نتخطى البنود المكتملة بدل إعادة المسار كله.
  bool _editingFromReview = false;

  VehicleBrand? _brand;
  VehicleModel? _model;
  VehicleGeneration? _generation;
  int? _year;
  VehicleTrim? _trim;
  VehicleColor? _color;
  List<String> _plateLetters = <String>[];

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) _step = _reviewStep;
    _loadCatalog();
  }

  @override
  void dispose() {
    _digitsController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final catalog = await VehicleCatalogService.instance.load();
      if (!mounted) return;
      final brands = catalog.brandsIn(widget.library);
      setState(() {
        _catalog = catalog;
        _brands = brands;
        _isLoading = false;
        _applyInitialSelection(catalog);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _isLoading = false;
      });
    }
  }

  void _applyInitialSelection(VehicleCatalog catalog) {
    final initial = widget.initial;
    if (initial == null) return;

    // نفضّل الماركة المفلترة حتى لا تظهر موديلات المكتبة الأخرى عند التعديل.
    VehicleBrand? libraryBrand;
    for (final brand in _brands) {
      if (brand.id == initial.brand.id) {
        libraryBrand = brand;
        break;
      }
    }
    _brand = libraryBrand ?? catalog.brand(initial.brand.id) ?? initial.brand;
    _model = catalog.model(initial.model.id) ?? initial.model;
    _generation =
        catalog.generation(initial.generation.id) ?? initial.generation;
    _trim = catalog.trim(initial.trim.id) ?? initial.trim;
    final initialColor = initial.color;
    _color = initialColor == null
        ? null
        : (catalog.color(initialColor.id) ?? initialColor);
    _year = initial.modelYear;

    final letters = initial.plateLetters;
    if (letters != null) {
      _plateLetters = letters.runes
          .map(String.fromCharCode)
          .where((letter) => letter.trim().isNotEmpty)
          .toList();
    }
    if (initial.plateDigits != null) {
      // الحقل يعرض أرقامًا عربية-هندية دائمًا.
      _digitsController.text = PlateUtils.toArabicIndic(initial.plateDigits!);
    }
  }

  void _goTo(int step) => setState(() => _step = step);

  void _goBack() {
    // تعديل بند من صفحة المراجعة: الرجوع يعود للمراجعة، لا يمشي في المعالج.
    if (_editingFromReview) {
      setState(() {
        _editingFromReview = false;
        _step = _reviewStep;
      });
      return;
    }
    // تعديل سيارة قائمة: الرجوع يخرج من الشاشة كاملة. المرور بخطوات التسجيل
    // (ماركة ← موديل ← سنة …) لطلب تعديل قائم كان يحبس المستخدم داخل المعالج.
    if (widget.initial != null || _step == 0) {
      Navigator.of(context).pop();
      return;
    }
    _goTo(_step - 1);
  }

  bool _isStepComplete(int step) {
    switch (step) {
      case 0:
        return _brand != null;
      case 1:
        return _model != null;
      case 2:
        return _year != null;
      case 3:
        return _trim != null;
      case 4:
        return _color != null;
      default:
        // اللوحة اختيارية، فهي لا تحجب المراجعة.
        return true;
    }
  }

  /// من صفحة المراجعة: انتقل لخطوة البند المطلوب مع استكمال أي بند ناقص بعدها.
  void _editFromReview(int step) {
    setState(() {
      _editingFromReview = true;
      _step = step;
    });
  }

  void _advanceFrom(int step) {
    if (!_editingFromReview) {
      setState(() => _step = step + 1);
      return;
    }
    setState(() {
      for (var next = step + 1; next < _reviewStep; next++) {
        if (!_isStepComplete(next)) {
          _step = next;
          return;
        }
      }
      _step = _reviewStep;
      _editingFromReview = false;
    });
  }

  void _selectBrand(VehicleBrand brand) {
    setState(() {
      if (_brand?.id != brand.id) {
        _model = null;
        _generation = null;
        _year = null;
        _trim = null;
      }
      _brand = brand;
    });
    _advanceFrom(0);
  }

  void _selectModel(VehicleModel model) {
    setState(() {
      if (_model?.id != model.id) {
        _generation = null;
        _year = null;
        _trim = null;
      }
      _model = model;
    });
    _advanceFrom(1);
  }

  /// سنوات الموديل كلها (اتحاد الأجيال)، الأحدث أولًا.
  List<int> _yearsFor(VehicleModel model) {
    final years = <int>{};
    for (final generation in model.generations) {
      years.addAll(generation.years);
    }
    return years.toList()..sort((a, b) => b.compareTo(a));
  }

  /// الجيل الذي تقع فيه السنة؛ عند التداخل نأخذ الأحدث.
  VehicleGeneration? _generationFor(VehicleModel model, int year) {
    VehicleGeneration? match;
    for (final generation in model.generations) {
      final last = generation.yearTo ?? DateTime.now().year;
      if (year < generation.yearFrom || year > last) continue;
      if (match == null || generation.yearFrom > match.yearFrom) {
        match = generation;
      }
    }
    return match;
  }

  void _selectYear(int year) {
    final generation = _generationFor(_model!, year);
    if (generation == null) return;
    setState(() {
      if (_year != year) _trim = null;
      _year = year;
      _generation = generation;
    });
    _advanceFrom(2);
  }

  void _selectTrim(VehicleTrim trim) {
    setState(() => _trim = trim);
    _advanceFrom(3);
  }

  void _selectColor(VehicleColor color) {
    setState(() => _color = color);
    _advanceFrom(4);
  }

  void _setPlateLetters(List<String> letters) {
    setState(() => _plateLetters = letters);
  }

  void _clearPlate() {
    setState(() {
      _plateLetters = <String>[];
      _digitsController.clear();
    });
  }

  /// يتحقق من تناسق اللوحة إن أُدخلت، ويعيد الحروف/الأرقام الجاهزة للحفظ.
  ({String letters, String digits, bool hasPlate})? _readPlate() {
    final l10n = AppLocalizations.of(context);
    final letters = _plateLetters.join();
    final digits = PlateUtils.toWesternDigits(_digitsController.text.trim());
    final hasPlate = letters.isNotEmpty || digits.isNotEmpty;

    if (hasPlate && !PlateUtils.isValidPlate(letters, digits)) {
      _showMessage(
        l10n?.vehiclePlateInvalid ??
            'أدخل الحروف والأرقام معًا (حتى 5 حروف و7 أرقام)، أو امسح اللوحة',
      );
      return null;
    }
    return (letters: letters, digits: digits, hasPlate: hasPlate);
  }

  void _openReview() {
    if (_readPlate() == null) return;
    setState(() {
      _editingFromReview = false;
      _step = _reviewStep;
    });
  }

  void _finish() {
    final l10n = AppLocalizations.of(context);
    final brand = _brand;
    final model = _model;
    final generation = _generation;
    final year = _year;
    final trim = _trim;
    final color = _color;

    if (brand == null ||
        model == null ||
        generation == null ||
        year == null ||
        trim == null ||
        color == null) {
      _showMessage(l10n?.selectCar ?? 'اختر السيارة');
      return;
    }

    final plate = _readPlate();
    if (plate == null) return;

    Navigator.of(context).pop(
      VehicleSelection(
        brand: brand,
        model: model,
        generation: generation,
        trim: trim,
        modelYear: year,
        color: color,
        plateLetters: plate.hasPlate ? plate.letters : null,
        plateDigits: plate.hasPlate ? plate.digits : null,
      ),
    );
  }

  void _showMessage(String message) {
    AppMessenger.showToast(
      context,
      message,
      background: AppColors.error,
    );
  }

  bool get _canProceed {
    switch (_step) {
      case 0:
        return _brand != null;
      case 1:
        return _model != null;
      case 2:
        return _year != null;
      case 3:
        return _trim != null;
      case 4:
        return _color != null;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
          onPressed: _goBack,
        ),
        title: Text(
          widget.library == VehicleLibrary.service
              ? (l10n?.vehicleServicePickerTitle ?? 'اختيار سيارة الخدمة')
              : (l10n?.selectVehicleTitle ?? 'اختيار السيارة'),
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.orangePrimary),
            )
          : _loadError != null
          ? _CatalogError(onRetry: _loadCatalog)
          : Column(
              children: [
                _ProgressHeader(step: _step, total: _stepCount),
                if (_step != _reviewStep)
                  _SelectionSummary(
                    brand: _brand,
                    model: _model,
                    year: _year,
                    trim: _trim,
                    color: _color,
                    isArabic: _isArabic,
                    onTapStep: _goTo,
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: _buildStep(),
                  ),
                ),
                _BottomBar(
                  visible: _step >= _reviewStep - 1,
                  enabled: _canProceed,
                  label: _step == _reviewStep
                      ? (l10n?.vehicleSave ?? 'حفظ السيارة')
                      : (l10n?.vehicleReviewAction ?? 'مراجعة البيانات'),
                  onPressed: _step == _reviewStep ? _finish : _openReview,
                ),
              ],
            ),
    );
  }

  Widget _buildStep() {
    final catalog = _catalog!;
    switch (_step) {
      case 0:
        return _BrandStep(
          key: const ValueKey('brand'),
          brands: _brands,
          selectedId: _brand?.id,
          isArabic: _isArabic,
          onSelected: _selectBrand,
        );
      case 1:
        return _ModelStep(
          key: const ValueKey('model'),
          brand: _brand!,
          selectedId: _model?.id,
          isArabic: _isArabic,
          onSelected: _selectModel,
        );
      case 2:
        return _YearStep(
          key: const ValueKey('year'),
          years: _yearsFor(_model!),
          selectedYear: _year,
          onSelected: _selectYear,
        );
      case 3:
        return _TrimStep(
          key: const ValueKey('trim'),
          generation: _generation!,
          selectedId: _trim?.id,
          isArabic: _isArabic,
          onSelected: _selectTrim,
          onUnknown: () => _selectTrim(_generation!.trims.first),
        );
      case 4:
        return _ColorStep(
          key: const ValueKey('color'),
          colors: catalog.colors,
          selectedId: _color?.id,
          isArabic: _isArabic,
          onSelected: _selectColor,
        );
      case 5:
        return _PlateStep(
          key: const ValueKey('plate'),
          letters: _plateLetters,
          digitsController: _digitsController,
          onLettersChanged: _setPlateLetters,
          onClear: _clearPlate,
        );
      default:
        return _ReviewStep(
          key: const ValueKey('review'),
          brand: _brand,
          model: _model,
          year: _year,
          trim: _trim,
          color: _color,
          plateLetters: _plateLetters.join(),
          plateDigits: PlateUtils.toWesternDigits(
            _digitsController.text.trim(),
          ),
          isArabic: _isArabic,
          onEdit: _editFromReview,
        );
    }
  }
}

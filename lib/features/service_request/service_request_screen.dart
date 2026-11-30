import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/auth/national_id_utils.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/models/vehicle.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/sound_effects_service.dart';
import '../../../core/services/vehicle_catalog_service.dart';
import '../../../core/utils/text_rules.dart';
import '../../../core/widgets/collapsing_header_scroll.dart';
import '../../../core/widgets/grouped_card.dart';
import '../../../core/widgets/success_moment_overlay.dart';
import '../../../l10n/app_localizations.dart';
import 'widgets/location_picker_widget.dart';
import 'widgets/car_selector_widget.dart';
import 'new_request_guard.dart';
import 'service_request_draft.dart';
import '../../core/services/app_messenger.dart';

class ServiceRequestScreen extends StatefulWidget {
  final String serviceId;

  const ServiceRequestScreen({
    super.key,
    required this.serviceId,
  });

  @override
  State<ServiceRequestScreen> createState() => _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends State<ServiceRequestScreen>
    with TickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;

  /// خريطة تحويل من معرّف الخدمة المستخدم في واجهة اختيار الخدمة
  /// إلى المعرّف الحقيقي المسجّل في جدول service_types بقاعدة البيانات.
  /// السببان مختلفان في التسمية (tires ≠ tire ، mechanic ≠ mechanical)
  /// وده اللي كان بيسبب خطأ foreign key عند الإرسال.
  static const Map<String, String> _serviceTypeIdMap = {
    'crane': 'crane',
    'tires': 'tire',
    'fuel': 'fuel',
    'battery': 'battery',
    'mechanic': 'mechanical',
  };

  /// يحلّ المعرّض المعروض (تسمية UI) إلى المعرّف الحقيقي المسجّل في جدول
  /// service_types. يعيد null إن كان المعرّف غير معروف حتى لا يُرسَل id مجهول
  /// يكسر قيد FK (السلوك القديم كان يمرّره كما هو صامتاً).
  String? _resolveServiceTypeId() {
    final real = _serviceTypeIdMap[widget.serviceId];
    if (real == null) {
      debugPrint('service_request: unknown service type "${widget.serviceId}"');
    }
    return real;
  }

  LatLng? _selectedLocation;
  VehicleSummary? _selectedVehicle;
  final _notesController = TextEditingController();
  final _notesFocusNode = FocusNode();

  /// اهتزاز خفيف للقلم عند فتح الشاشة (تلميح بصري أن هذا المكان للكتابة).
  late final AnimationController _pencilShakeController;
  late final Animation<double> _pencilShake;

  /// اهتزاز المنبّه كرنين عند كل تبديل للخيار (تفعيل/تعطيل).
  late final AnimationController _alarmShakeController;
  late final Animation<double> _alarmShake;

  /// وصف العطل إجباري: كلمتان على الأقل تكفي ليفهم المزوّد المشكلة، ولا
  /// نطالب بعدد أحرف يجعل العميل يكتب حشواً.
  static const int _minDescriptionWords = 2;
  bool _notesMissing = false;
  bool _notesValid = false;

  /// خيارات العميل عند إنشاء الطلب:
  /// 1) إلغاء الطلب تلقائياً بعد 5 دقائق — مفعّل افتراضياً (يستطيع العميل تعطيله).
  /// 2) مشاركة رقم الهاتف مع المزوّد — معطّل افتراضياً (اختيار العميل).
  bool _autoCancel = true;

  /// حالة الإرسال: حفظ الطلب -> ضغط الصور -> رفع الصور
  bool _isSubmitting = false;
  String _submitStatusText = '';

  final List<XFile> _pickedImages = [];
  final ImagePicker _picker = ImagePicker();

  List<VehicleSummary> _userVehicles = [];
  bool _isLoadingCars = true;
  bool _carLoadFailed = false;

  /// يبقى true حتى تكتمل تعبئة النموذج الأولية (السيارات + المسودة) فتُبنى
  /// الخريطة مرة واحدة بموقعها النهائي.
  bool _loadingExistingOrder = true;

  /// مسودة النموذج المحفوظة محلياً: تُستعاد عند إعادة فتح النموذج بعد انتهاء
  /// العملية، وتُمسح عند نجاح الإرسال أو عند الخروج اليدوي من الشاشة.
  static const Duration _draftSaveDebounce = Duration(milliseconds: 700);
  final ServiceRequestDraftStore _draftStore = ServiceRequestDraftStore();
  Timer? _draftSaveTimer;
  bool _restoringDraft = false;

  /// كل كتابات المسودة تُجرى بالترتيب عبر سلسلة واحدة — يمنع سباقاً بين حفظ
  /// معلّق والمسح عند الإرسال/الخروج (المسح ينتظر أي حفظ جارٍ ليسبقه).
  Future<void> _draftWrites = Future<void>.value();

  Future<void> _pickImage(ImageSource source) async {
    final l10n = AppLocalizations.of(context);
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (status.isPermanentlyDenied) {
          openAppSettings();
          return;
        }
        if (!status.isGranted) return;
      } else {
        if (Platform.isAndroid) {
          // محاولة طلب أذونات الصور لأندرويد 13+ أو التخزين للأقدم
          final photos = await Permission.photos.request();
          if (!photos.isGranted && !photos.isLimited) {
            final storage = await Permission.storage.request();
            if (!storage.isGranted && !storage.isLimited) {
              if (storage.isPermanentlyDenied) openAppSettings();
              return;
            }
          }
        } else {
          final photos = await Permission.photos.request();
          if (!photos.isGranted && !photos.isLimited) {
            if (photos.isPermanentlyDenied) openAppSettings();
            return;
          }
        }
      }

      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 70,
      );
      if (image != null) {
        setState(() {
          _pickedImages.add(image);
        });
        _scheduleDraftSave();
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.errorWithDetail('$e') ?? 'حدث خطأ: $e',
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _pickedImages.removeAt(index);
    });
    _scheduleDraftSave();
  }

  void _showImagePickerOptions() {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n?.attachImages ?? 'إرفاق صور',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPickerOption(
                    icon: Icons.camera_alt_rounded,
                    label: l10n?.camera ?? 'الكاميرا',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                    isDark: isDark,
                  ),
                  _buildPickerOption(
                    icon: Icons.photo_library_rounded,
                    label: l10n?.gallery ?? 'المعرض',
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                    isDark: isDark,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _resolveServiceColor().withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: _resolveServiceColor(), size: 30),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _pencilShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pencilShake = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.16), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -0.16, end: 0.16), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.16, end: -0.12), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.12, end: 0.09), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.09, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(parent: _pencilShakeController, curve: Curves.easeInOut),
    );
    _alarmShakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _alarmShake = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.28), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -0.28, end: 0.28), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.28, end: -0.22), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.22, end: 0.18), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.18, end: -0.10), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.10, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(parent: _alarmShakeController, curve: Curves.easeInOut),
    );
    // الاهتزاز مرة واحدة عند الدخول فقط — لا يتكرر.
    _pencilShakeController.forward();
    _notesController.addListener(_onNotesChanged);
    _initForm();
    // بدء تحديد دقيق في الخلفية (pre-warm) ليكون جاهزاً عند ضغط «موقعي»
    LocationService.instance.prewarmRefinedPosition();
  }

  /// تسلسل آمن: تحميل السيارات أولاً، ثم تعبئة المسودة المحفوظة محلياً
  /// (آخر تعديلات المستخدم تتغلب على القيم الافتراضية).
  Future<void> _initForm() async {
    await _loadUserCars();
    await _applySavedDraft();
    // إنهاء «الحاوية المستقرة» بعد اكتمال كل التعبئة — تُبنى الخريطة مرة
    // واحدة بموقعها النهائي دون أن «تقفز».
    if (mounted) setState(() => _loadingExistingOrder = false);
  }

  void _onNotesChanged() {
    if (_restoringDraft) return;
    final valid = hasMinWords(_notesController.text, _minDescriptionWords);
    if (valid != _notesValid || (_notesMissing && valid)) {
      setState(() {
        _notesValid = valid;
        if (valid) _notesMissing = false;
      });
    }
    _scheduleDraftSave();
  }

  @override
  void dispose() {
    _alarmShakeController.dispose();
    _pencilShakeController.dispose();
    _draftSaveTimer?.cancel();
    _notesController.removeListener(_onNotesChanged);
    _notesFocusNode.dispose();
    // الخروج اليدوي من النموذج ينهي المسودة؛ أما موت العملية/النشاط فتبقى
    // المسودة على القرص لتُستعاد في الجلسة التالية.
    unawaited(_discardDraft());
    _notesController.dispose();
    super.dispose();
  }

  /// يجدّول حفظاً مؤجلاً بعد هدوء قصير من آخر تغيير — يمنع ضغط عمليات الكتابة
  /// على القرص مع كل حرف/نقرة.
  void _scheduleDraftSave() {
    if (_restoringDraft) return;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(_draftSaveDebounce, _saveDraft);
  }

  Future<void> _saveDraft() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;
    final draft = ServiceRequestDraft(
      userId: userId,
      serviceId: widget.serviceId,
      serviceTypeId: _resolveServiceTypeId(),
      latitude: _selectedLocation?.latitude,
      longitude: _selectedLocation?.longitude,
      vehicleId: _selectedVehicle?.vehicle.id,
      notes: _notesController.text.trim(),
      autoCancel: _autoCancel,
      imagePaths: _pickedImages.map((img) => img.path).toList(),
      savedAt: DateTime.now(),
    );
    try {
      await _enqueueDraftWrite(() =>
          draft.hasContent ? _draftStore.save(draft) : _draftStore.clear());
    } catch (e) {
      debugPrint('save service request draft failed: $e');
    }
  }

  /// يمسح المسودة بعد استكمال أي حفظ جارٍ (يُستدعى عند الإرسال والخروج).
  Future<void> _discardDraft() async {
    _draftSaveTimer?.cancel();
    try {
      await _enqueueDraftWrite(_draftStore.clear);
    } catch (_) {
      // المسح فشل — تجاهل: لن تُستعاد مسودة حديثة إلا بعد فتح النموذج مجدداً.
    }
  }

  Future<void> _enqueueDraftWrite(Future<void> Function() write) {
    final operation = _draftWrites.then((_) => write());
    _draftWrites = operation.catchError((Object _) {});
    return operation;
  }

  /// يجلب سيارات المستخدم من جدول `vehicles` ويحلّ أسماءها من كتالوج
  /// السيارات (ماركة/موديل/فئة/لون).
  Future<void> _loadUserCars() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      setState(() {
        _isLoadingCars = false;
        _carLoadFailed = true;
      });
      return;
    }

    setState(() {
      _isLoadingCars = true;
      _carLoadFailed = false;
    });

    try {
      final catalog = await VehicleCatalogService.instance.load();
      final response = await _client
          .from('vehicles')
          .select(
            'id, user_id, trim_id, model_year, color_id, '
            'plate_letters, plate_digits, is_default, created_at',
          )
          .eq('user_id', userId)
          .order('created_at', ascending: true);

      final vehicles = response
          .map((json) => Vehicle.fromJson(json).resolve(catalog))
          .toList();

      if (!mounted) return;
      setState(() {
        _userVehicles = vehicles;
        _isLoadingCars = false;
        // حافظ على الاختيار الحالي إن ما زال موجوداً، وإلا اختر الافتراضية.
        final currentId = _selectedVehicle?.vehicle.id;
        final current = currentId == null
            ? null
            : _findVehicle(vehicles, currentId);
        _selectedVehicle = current ?? _defaultVehicle(vehicles);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingCars = false;
          _carLoadFailed = true;
        });
      }
    }
  }

  VehicleSummary? _findVehicle(List<VehicleSummary> list, String id) {
    for (final summary in list) {
      if (summary.vehicle.id == id) return summary;
    }
    return null;
  }

  VehicleSummary? _defaultVehicle(List<VehicleSummary> list) {
    for (final summary in list) {
      if (summary.vehicle.isDefault) return summary;
    }
    return list.length == 1 ? list.first : null;
  }

  /// يستعيد مسودة محفوظة محلياً وتطبقها على النموذج (إن كانت حديثة وتخصّ هذا
  /// المستخدم والمعرّف نفسه). مسودة قديمة أو لأخرى/لحساب آخر تُمسح ولا تُطبق.
  Future<void> _applySavedDraft() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      final draft = await _draftStore.load();
      if (draft == null) return;

      final isFresh =
          DateTime.now().difference(draft.savedAt) < ServiceRequestDraft.stalenessWindow;
      if (!isFresh || draft.userId != userId || draft.serviceId != widget.serviceId) {
        await _discardDraft();
        return;
      }

      // الصور: نحتفظ فقط بالمسارات التي ما زالت تشير لملف قائم وقت الاستعادة.
      final validImagePaths =
          draft.imagePaths.where((path) => File(path).existsSync()).toList();

      _restoringDraft = true;
      setState(() {
        if (draft.latitude != null && draft.longitude != null) {
          _selectedLocation = LatLng(draft.latitude!, draft.longitude!);
        }
        _notesController.text = draft.notes;
        _notesValid = hasMinWords(draft.notes, _minDescriptionWords);
        _autoCancel = draft.autoCancel;
        final vehicle = _matchVehicle(draft);
        if (vehicle != null) _selectedVehicle = vehicle;
      });
      if (validImagePaths.isNotEmpty) {
        setState(() {
          _pickedImages
            ..clear()
            ..addAll(validImagePaths.map(XFile.new));
        });
      }
      _restoringDraft = false;
    } catch (e) {
      debugPrint('apply saved service request draft failed: $e');
    }
  }

  /// يطابق السيارة المحفوظة في المسودة مع سيارات المستخدم الحالية بالمعرّف.
  VehicleSummary? _matchVehicle(ServiceRequestDraft draft) {
    final vehicleId = draft.vehicleId;
    if (vehicleId == null) return null;
    return _findVehicle(_userVehicles, vehicleId);
  }

  /// بوابة إرسال الطلب: يتأكد (بجلب طازج) أن العميل يملك رقماً قومياً صالحاً.
  /// عند النقص/الخطأ يعرض حواراً يوجّه للبيانات الشخصية عبر push() ليظل
  /// النموذج (والمسودة) حياً في المكدس، ثم يعيد الفحص بعد العودة.
  /// يعيد true للمتابعة، false عند الإلغاء أو تعذّر الفحص/الشبكة.
  Future<bool> _confirmNationalIdGate(String userId) async {
    final l10n = AppLocalizations.of(context);
    final isArabic = l10n?.localeName.startsWith('ar') ?? true;

    while (true) {
      String? nationalId;
      try {
        final row = await _client
            .from('profiles')
            .select('national_id')
            .eq('id', userId)
            .single();
        nationalId = row['national_id'] as String?;
      } catch (e) {
        debugPrint('national id gate fetch failed: $e');
        if (mounted) {
          AppMessenger.showToast(
            context,
            l10n?.connectionError ?? 'حدث خطأ في الاتصال، حاول مرة أخرى.',
            background: AppColors.error,
          );
        }
        return false;
      }

      if (NationalIdUtils.isValid(nationalId)) return true;
      if (!mounted) return false;

      final go = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(
            l10n?.nationalIdRequiredToOrderTitle ??
                (isArabic ? 'الرقم القومي مطلوب' : 'National ID required'),
          ),
          content: Text(
            l10n?.needNationalIdFirst ??
                (isArabic
                    ? 'لإرسال طلب خدمة يجب إضافة رقمك القومي الصحيح أولاً في بياناتك الشخصية.'
                    : 'To submit a service request, add your valid national ID in your personal info first.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n?.cancel ?? (isArabic ? 'إلغاء' : 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n?.goToPersonalInfo ??
                  (isArabic ? 'الذهاب للبيانات الشخصية' : 'Go to personal info')),
            ),
          ],
        ),
      );

      if (go != true || !mounted) return false;

      // push() لا go(): النموذج الحالي ومسودته يبقيان في المكدس حتى تُحدَّث
      // البيانات ثم نعود، فيُعاد الفحص من جلب طازج.
      await context.push('/profile/edit');
    }
  }

  /// يقرأ الطلبات النشطة للعميل ويقرر هل تُمنع هذه السيارة من طلب جديد.
  /// فشل القراءة (شبكة) لا يمنع: الخادم هو الحكم النهائي، ولا نمنع مالكاً
  /// شرعياً بسبب اتصال متقطع.
  Future<({NewRequestBlock block, ActiveOrderRow? order})>
  _checkNewRequestBlock(String userId) async {
    try {
      final rows = await _client
          .from('orders')
          .select('id, vehicle_id, is_sos, status')
          .eq('car_owner_id', userId)
          .inFilter('status', [
            ...ActiveOrderRow.activeStatuses,
            'awaiting_completion',
          ]);
      final active = rows
          .whereType<Map<String, dynamic>>()
          .map(ActiveOrderRow.fromJson)
          .toList(growable: false);
      final vehicleId = _selectedVehicle!.vehicle.id;
      final block = evaluateNewRequest(
        activeOrders: active,
        vehicleId: vehicleId,
      );
      return (
        block: block,
        order: block == NewRequestBlock.closureRequired
            ? closureRequiredOrder(active)
            : activeOrderForVehicle(active, vehicleId),
      );
    } catch (e) {
      debugPrint('active orders guard failed: $e');
      return (block: NewRequestBlock.none, order: null);
    }
  }

  Future<void> _showActiveOrderBlockDialog(
    NewRequestBlock block,
    ActiveOrderRow? order,
  ) async {
    final l10n = AppLocalizations.of(context);
    final isArabic = l10n?.localeName.startsWith('ar') ?? true;
    final sameVehicle = block == NewRequestBlock.sameVehicle;
    final closureRequired = block == NewRequestBlock.closureRequired;

    final follow = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          closureRequired
              ? (l10n?.orderClosureRequiredTitle ?? 'فيه طلب لسه معلّق')
              : sameVehicle
              ? (l10n?.activeOrderSameVehicleTitle ??
                  (isArabic
                      ? 'العربية دي عليها طلب نشط'
                      : 'This car already has an active order'))
              : (l10n?.activeOrderLimitTitle ??
                  (isArabic
                      ? 'وصلت لحد الطلبات النشطة'
                      : 'Active order limit reached')),
        ),
        content: Text(
          closureRequired
              ? (l10n?.orderClosureRequiredBody ??
                  'المزوّد أتمّ خدمة طلب سابق ومستني تأكيدك للإغلاق. مش هتقدر تطلب خدمة جديدة (ولا نجدة) قبل ما تقفله.')
              : sameVehicle
              ? (l10n?.activeOrderSameVehicleBody ??
                  (isArabic
                      ? 'ما ينفعش يتبعت لنفس العربية طلبين في نفس الوقت — تابع الطلب الشغّال لحد ما يخلص.'
                      : "You can't send two active requests for the same car — follow the running order first."))
              : (l10n?.rpcErrorActiveOrderLimit ??
                  (isArabic
                      ? 'لديك طلبان نشطان بالفعل — تابع أحدهما قبل إرسال طلب جديد.'
                      : 'You already have two active orders — follow one before sending a new request.')),
        ),
        actions: [
          if (!closureRequired)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n?.activeOrderOk ?? (isArabic ? 'تمام' : 'OK')),
            ),
          if (order != null)
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                closureRequired
                    ? (l10n?.orderClosureRequiredOpen ?? 'افتح الطلب المعلّق')
                    : (l10n?.activeOrderBusyFollow ??
                        (isArabic ? 'متابعة الطلب' : 'Follow order')),
              ),
            ),
        ],
      ),
    );

    if (follow != true || !mounted || order == null) return;
    await context.push(
      order.isSos
          ? '/sos?orderId=${order.id}'
          : '/request/track?orderId=${order.id}',
    );
  }

  Future<void> _submitRequest() async {
    // حارس التكرار قبل أي await: نقرتان سريعتان كانتا تفتحان شاشة المزوّدين
    // مرتين، فيصل المستخدم لاحقًا لإنشاء طلبين لنفس المشكلة.
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);

    if (_selectedLocation == null) {
      AppMessenger.showToast(
        context,
        l10n?.selectLocationOnMap ?? 'يرجى تحديد موقع السيارة على الخريطة',
        background: Colors.red,
      );
      return;
    }

    if (_selectedVehicle == null) {
      AppMessenger.showToast(
        context,
        l10n?.selectCarFirst ?? 'يرجى اختيار السيارة أولاً',
        background: Colors.red,
      );
      return;
    }

    // الوصف إجباري: الطلب بلا وصف يجعل المزوّد يصل بلا تصوّر للمشكلة.
    if (!hasMinWords(_notesController.text, _minDescriptionWords)) {
      setState(() => _notesMissing = true);
      _notesFocusNode.requestFocus();
      AppMessenger.showToast(
        context,
        l10n?.faultDescriptionRequiredError ??
            'اكتب كلمتين على الأقل حتى يفهم المزوّد المشكلة',
        background: AppColors.error,
      );
      return;
    }

    final userId = _client.auth.currentUser?.id;
    if (userId == null) return;

    final realServiceTypeId = _resolveServiceTypeId();
    if (realServiceTypeId == null) {
      if (mounted) {
        AppMessenger.showToast(
          context,
          l10n?.unknownServiceType ?? 'نوع الخدمة غير معروف، يرجى تحديث التطبيق',
          background: AppColors.error,
        );
      }
      return;
    }

    // بوابة الرقم القومي: لا يُرسَل طلب خدمة إلا بوجود رقم قومي صالح لدى
    // العميل (فحص طازج). يُوجَّه المستخدم لبياناته الشخصية عند نقصه أو
    // عدم صحته — والرجوع يعيد الفحص حتى يلتزم الشرط أو يُلغى الإرسال.
    // القفل يبدأ قبل أول await: كل الفحوصات أعلاه متزامنة، فيظهر تجميد
    // الشاشة مع نفس النقرة بدل أن ينتظر فحص الرقم القومي.
    setState(() {
      _isSubmitting = true;
      _submitStatusText = l10n?.preparingYourRequest ?? 'جاري تجهيز طلبك...';
    });

    if (!await _confirmNationalIdGate(userId)) {
      if (mounted) setState(() => _isSubmitting = false);
      return;
    }

    // حارس التكرار عبر الأجهزة: نفس السيارة لا تُطلب مرتين في نفس الوقت،
    // وسقف الخادم (طلبان نشطان) يُكتشف هنا بدل ما يضيع وقت اختيار المزوّد.
    final guard = await _checkNewRequestBlock(userId);
    if (!mounted) return;
    if (guard.block != NewRequestBlock.none) {
      setState(() => _isSubmitting = false);
      await _showActiveOrderBlockDialog(guard.block, guard.order);
      return;
    }

    // لا يُنشأ أي صف في قاعدة البيانات هنا: يُحفظ النموذج كمسودة محلية فقط ثم
    // ننتقل لاختيار المزوّد. الطلب الحقيقي يُنشأ ذرّياً في شاشة تفاصيل المزوّد
    // لحظة التأكيد (RPC create_order_for_provider) — فإن أُغلق التطبيق الآن لا
    // يوجد أي طلب معلّق يتيم في قاعدة البيانات.
    try {
      // حفظ نهائي (يمرّ عبر سلسلة الكتابات فينتظر أي حفظ مؤجل جارٍ) لضمان
      // توفّر المسودة في شاشة المزوّد حتى لو انتقل المستخدم بسرعة.
      await _saveDraft();

      unawaited(
        SoundEffectsService.instance.play(SoundEffect.requestSubmitted),
      );
      if (!mounted) return;

      // لحظة نجاح قصيرة (ثانيتان) قبل فتح اختيار المزوّد: تأكيد واضح أن
      // الطلب سُجّل، بدل انتقال فوري قد يبدو كأنه ضغط لم يحدث.
      await SuccessMomentOverlay.show(
        context,
        title: l10n?.orderCreatedTitle ?? 'تم إنشاء الطلب',
        body: l10n?.orderCreatedBody ?? 'اختر المزوّد الأنسب لك من القائمة.',
      );
      if (!mounted) return;

      setState(() => _isSubmitting = false);
      // push() بدلاً من go(): النموذج (ومسودته) يبقى في المكدس تحت شاشة
      // المزوّدين، فزرّ الرجوع يعيد لنموذج معبّأ بدل نموذج فارغ.
      context.push(
        '/request/providers?serviceId=$realServiceTypeId'
        '&lat=${_selectedLocation!.latitude}'
        '&lng=${_selectedLocation!.longitude}',
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        AppMessenger.showToast(
          context,
          RpcErrorTranslator.translate(e, AppLocalizations.of(context)),
          background: AppColors.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: Stack(
        children: [
          _buildMainContent(context, isDark, l10n),
          if (_isSubmitting) _buildSubmittingOverlay(context, isDark),
        ],
      ),
    );
  }

  String _resolveServiceTitle(AppLocalizations? l10n) {
    switch (widget.serviceId) {
      case 'crane':
        return l10n?.crane ?? 'ونش S.O.S';
      case 'tires':
        return l10n?.tire ?? 'خدمات الإطارات';
      case 'fuel':
        return l10n?.fuel ?? 'تزويد بنزين';
      case 'battery':
        return l10n?.battery ?? 'بطاريات / كهرباء';
      case 'mechanic':
        return l10n?.mechanical ?? 'ميكانيكي طوارئ';
      default:
        return l10n?.requestService ?? 'خدمة طوارئ';
    }
  }

  /// تجميد فوري للنموذج عند الضغط: تعتيم يتلاشى للداخل مع البطاقة بدل ظهور
  /// مفاجئ، حتى يُقرأ القفل كاستجابة لا كومیض.
  Widget _buildSubmittingOverlay(BuildContext context, bool isDark) {
    final l10n = AppLocalizations.of(context);
    final accent = _resolveServiceColor();

    return Positioned.fill(
      child: AbsorbPointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          builder: (context, value, child) => ColoredBox(
            color: Colors.black.withValues(alpha: 0.45 * value),
            child: Opacity(
              opacity: value,
              child: Transform.scale(
                scale: 0.96 + 0.04 * value,
                child: child,
              ),
            ),
          ),
          child: Center(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _submitStatusText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n?.pleaseWaitDontClose ?? 'يرجى الانتظار، لا تغلق التطبيق',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _resolveServiceIcon() {
    switch (widget.serviceId) {
      case 'crane':
        return Icons.fire_truck_rounded;
      case 'tires':
        return Icons.tire_repair_rounded;
      case 'fuel':
        return Icons.local_gas_station_rounded;
      case 'battery':
        return Icons.battery_charging_full_rounded;
      case 'mechanic':
        return Icons.build_rounded;
      default:
        return Icons.handyman_rounded;
    }
  }

  Color _resolveServiceColor() {
    switch (widget.serviceId) {
      case 'crane':
        return AppColors.orangePrimary;
      case 'tires':
        return const Color(0xFF28A745);
      case 'fuel':
        return const Color(0xFF007BFF);
      case 'battery':
        return const Color(0xFF6F42C1);
      case 'mechanic':
        return const Color(0xFFDC3545);
      default:
        return AppColors.orangePrimary;
    }
  }

  Widget _buildMainContent(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: CollapsingHeaderScroll(
              header: _buildHeaderCard(context, isDark, l10n),
              pinnedBar: _buildPinnedBar(context, isDark, l10n),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.only(top: 0, bottom: 20),
                  sliver: SliverToBoxAdapter(
                    child: _buildFormCard(context, isDark, l10n),
                  ),
                ),
              ],
            ),
          ),
          _buildSubmitBar(context, isDark, l10n),
        ],
      ),
    );
  }

  /// تدرّج الهيدر وشریطه الرفیع من نفس اللون والظل، حتى يبدو الشريط امتداداً
  /// للبطاقة لا شريطاً منفصلاً.
  BoxDecoration _headerDecoration(
    Color accent,
    bool isDark, {
    double radius = 24,
  }) {
    final gradientStart = Color.lerp(const Color(0xFF17171B), accent, 0.20)!;
    final gradientEnd = Color.lerp(const Color(0xFF17171B), accent, 0.62)!;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [gradientStart, gradientEnd],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: isDark ? 0.22 : 0.16),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }

  /// الصف العلوي الثابت: رجوع + رقم الخطوة. يُعرض داخل البطاقة الكبيرة وفي
  /// الشريط الرفيع معاً، فتسليم البطاقة للشريط أثناء السحب يبدو حلولاً في
  /// مكانه لا قفزة.
  Widget _buildStepRow(AppLocalizations? l10n) {
    return Row(
      children: [
        _HeaderCircleButton(
          icon: Icons.arrow_back_ios_rounded,
          onTap: () => context.pop(),
          tooltip: l10n?.backLabel ?? 'رجوع',
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              l10n?.createOrderStepLabel ?? 'الخطوة 1 من 2',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 17,
                fontWeight: FontWeight.bold,
                height: 1.2,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// هيدر الصفحة: مستطيل واحد يتدرّج لون الخدمة على كامل مساحته، مع أيقونة
  /// الخدمة واسمها، ورقم الخطوة كبيراً في الطرف المقابل لاسم الخدمة.
  Widget _buildHeaderCard(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final accent = _resolveServiceColor();
    final subtitleStyle = TextStyle(
      fontFamily: 'Cairo',
      fontSize: 12,
      height: 1.4,
      color: Colors.white.withValues(alpha: 0.72),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 16, 18),
      decoration: _headerDecoration(accent, isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepRow(l10n),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withValues(alpha: 0.14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(_resolveServiceIcon(), size: 25, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  _resolveServiceTitle(l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // سيارة 3D بلغة الواجهة: نسخة إنجليزية ونسخة عربية (اتجاه الرسم
              // نفسه يتبع اللغة). تقف أسفل «الخطوة 1 من 2» في الطرف المقابل
              // لاسم الخدمة، فيتوزّع الهيدر يميناً ويساراً.
              Image.asset(
                Localizations.localeOf(context).languageCode == 'en'
                    ? 'assets/3d car/3d car ceow.png'
                    : 'assets/3d car/3d car ceow2.png',
                width: 180,
                height: 108,
                fit: BoxFit.contain,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n?.createOrderHeaderSubtitle ??
                'حدّد الموقع والعربية واوصف العطل عشان نوصّلك بأقرب مزوّد',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: subtitleStyle,
          ),
        ],
      ),
    );
  }

  /// الشريط الرفيع الذي يثبت بعد تمرير البطاقة: نفس صف الخطوة فقط.
  Widget _buildPinnedBar(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      height: 52,
      padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 16, 7),
      decoration: _headerDecoration(_resolveServiceColor(), isDark, radius: 18),
      child: _buildStepRow(l10n),
    );
  }

  /// كل عناصر النموذج في كارت واحد بحواف ناعمة، تفصلها خطوط رفيعة بدل
  /// بطاقة مستقلة لكل حقل.
  Widget _buildFormCard(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    return GroupedCard(
      dividerIndent: 16,
      dividerEndIndent: 16,
      children: [
        _buildLocationSection(context, isDark, l10n),
        _buildCarSection(context, isDark, l10n),
        _buildDescriptionSection(context, isDark, l10n),
        _buildOptionsSection(context, isDark, l10n),
        _buildHowToOrderSection(context, isDark, l10n),
      ],
    );
  }

  Widget _buildSectionHeader(
    bool isDark, {
    int? step,
    required String title,
    String? subtitle,
    Widget? trailing,
  }) {
    final accent = _resolveServiceColor();
    return Row(
      children: [
        if (step != null) ...[
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$step',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
        ?trailing,
      ],
    );
  }

  Widget _buildLocationSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            isDark,
            step: 1,
            title: l10n?.faultLocation ?? 'موقع العطل',
            subtitle:
                l10n?.tapMapToSetLocation ?? 'اضغط على الخريطة لتحديد الموقع',
          ),
          const SizedBox(height: 12),
          // إطار كارت الخريطة: حشوة رفيعة + حدود + ظل خفيف حتى تُقرأ الخريطة
          // كعنصر مُبروز داخل الكارت لا كلصقة على الصفحة.
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: _loadingExistingOrder
                ? Container(
                    height: 320,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkCard
                          : AppColors.lightBackground,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: _resolveServiceColor(),
                        ),
                      ),
                    ),
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: LocationPickerWidget(
                      accentColor: _resolveServiceColor(),
                      // هزة من الهاتف لحظة تثبيت موقع العميل على الخريطة.
                      hapticFeedback: true,
                      // الموقع المختار/المستعاد يُمرَّر كموقع أولي — يشمل طلباً
                      // معلّقاً أو مسودة مستعادة. لا يُفعَّل التحديد التلقائي إن
                      // كان الموقع محدداً مسبقاً حتى لا تُستبدل قيمتها بموقع الجهاز.
                      initialLocation: _selectedLocation,
                      autoLocate: _selectedLocation == null,
                      onLocationChanged: (latLng) {
                        setState(() => _selectedLocation = latLng);
                        _scheduleDraftSave();
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    Future<void> manageCars() async {
      await context.push('/profile/cars');
      if (mounted) _loadUserCars();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            isDark,
            step: 2,
            title: l10n?.brokenDownCar ?? 'السيارة المتعطلة',
            trailing: IconButton(
              onPressed: manageCars,
              tooltip: l10n?.manageCars ?? 'إدارة السيارات',
              icon: Icon(
                Icons.tune_rounded,
                size: 19,
                color: _resolveServiceColor(),
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(
                width: 36,
                height: 36,
              ),
              padding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 8),
          _isLoadingCars
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: _resolveServiceColor(),
                      ),
                    ),
                  ),
                )
              : CarSelectorWidget(
                  embedded: true,
                  accentColor: _resolveServiceColor(),
                  vehicles: _userVehicles,
                  selectedVehicle: _selectedVehicle,
                  loadFailed: _carLoadFailed,
                  onRetry: _loadUserCars,
                  onManageCars: manageCars,
                  onVehicleSelected: (vehicle) {
                    setState(() => _selectedVehicle = vehicle);
                    _scheduleDraftSave();
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildDescriptionSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final fill = isDark ? AppColors.darkSurface : AppColors.lightBackground;
    final accent = _resolveServiceColor();

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: _notesMissing ? AppColors.error : Colors.transparent,
        width: 1,
      ),
    );
    // أخضر هادئ لحظة تحقق الشرط — تأكيد بصري قبل الضغط على «متابعة».
    final validBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: AppColors.success.withValues(alpha: 0.65),
        width: 1.4,
      ),
    );

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            isDark,
            step: 3,
            title: l10n?.faultDescription ?? 'وصف العطل / ملاحظات',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                l10n?.requiredLabel ?? 'مطلوب',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // نصيحة توجّه العميل لوصف يفيد المزوّد — لا نطالبه بالكتابة فقط.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.09 : 0.07),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.tips_and_updates_rounded,
                      size: 17,
                      color: accent,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        l10n?.faultGuidanceTitle ??
                            'وصف واضح = مزوّد أسرع وأدق',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildGuidanceTip(
                  accent,
                  secondary,
                  l10n?.faultGuidanceTip1 ??
                      'اكتب اللي بيحصل بالظبط: صوت، اهتزاز، لمبة في التابلوه...',
                ),
                _buildGuidanceTip(
                  accent,
                  secondary,
                  l10n?.faultGuidanceTip2 ??
                      'وضّح من امتى بدأت، وهل حصلت قبل كده',
                ),
                _buildGuidanceTip(
                  accent,
                  secondary,
                  l10n?.faultGuidanceTip3 ??
                      'صور واضحة للعطل بتساعد المزوّد يجهّز العدة الصح',
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Stack(
            children: [
              TextField(
                controller: _notesController,
                focusNode: _notesFocusNode,
                minLines: 4,
                maxLines: 5,
                textInputAction: TextInputAction.newline,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  height: 1.5,
                  color: primary,
                ),
                decoration: InputDecoration(
                  hintText:
                      l10n?.faultDescriptionPencilHint ??
                      'اكتب كلمتين على الأقل عن المشكلة...',
                  hintStyle: TextStyle(fontFamily: 'Cairo', color: secondary),
                  filled: true,
                  fillColor: fill,
                  // مساحة سفلية إضافية حتى لا يلمس آخر سطر أيقونة القلم.
                  contentPadding: const EdgeInsetsDirectional.fromSTEB(
                    14,
                    14,
                    14,
                    30,
                  ),
                  border: border,
                  enabledBorder: _notesValid ? validBorder : border,
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: _notesMissing
                          ? AppColors.error
                          : (_notesValid ? AppColors.success : accent),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              // القلم في الزاوية السفلية يوضّح أن هذا المكان للكتابة،
              // ويهتز مرة واحدة عند فتح الشاشة لجذب الانتباه إليه.
              PositionedDirectional(
                bottom: 8,
                start: 12,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _pencilShake,
                    builder: (context, child) => Transform.rotate(
                      angle: _pencilShake.value,
                      child: child,
                    ),
                    child: Icon(
                      Icons.edit_rounded,
                      size: 17,
                      color: _notesMissing
                          ? AppColors.error
                          : (_notesValid ? AppColors.success : secondary),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                _notesValid
                    ? Icons.check_circle_rounded
                    : Icons.short_text_rounded,
                size: 14,
                color: _notesValid ? AppColors.success : secondary,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  _notesValid
                      ? (l10n?.faultDescriptionWordsDone ??
                            'تمام، الوصف كفاية')
                      : (l10n?.faultDescriptionWordsProgress(
                            countWords(_notesController.text),
                            _minDescriptionWords,
                          ) ??
                          '${countWords(_notesController.text)} من $_minDescriptionWords كلمات'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    color: _notesValid ? AppColors.success : secondary,
                  ),
                ),
              ),
            ],
          ),
          if (_notesMissing) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 14,
                  color: AppColors.error,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n?.faultDescriptionRequiredError ??
                        'اكتب كلمتين على الأقل حتى يفهم المزوّد المشكلة',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_pickedImages.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _pickedImages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(
                          File(_pickedImages[index].path),
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                        ),
                      ),
                      PositionedDirectional(
                        top: 4,
                        end: 4,
                        child: GestureDetector(
                          onTap: () => _removeImage(index),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _showImagePickerOptions,
              borderRadius: BorderRadius.circular(14),
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 19,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n?.addPhotosOptional ?? 'إضافة صور (اختياري)',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ),
                    if (_pickedImages.isNotEmpty)
                      Text(
                        '${_pickedImages.length}',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: secondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuidanceTip(
    Color accent,
    Color textColor,
    String text, {
    bool last = false,
  }) {
    return Padding(
      padding: EdgeInsetsDirectional.only(start: 2, bottom: last ? 0 : 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.7),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11.5,
                height: 1.5,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionsSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final accent = _resolveServiceColor();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedBuilder(
              animation: _alarmShake,
              builder: (context, child) => Transform.rotate(
                angle: _alarmShake.value,
                alignment: Alignment.topCenter,
                child: child,
              ),
              child: Icon(
                Icons.timer_outlined,
                size: 19,
                color: accent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.autoCancelTitle ?? 'إلغاء الطلب تلقائياً بعد 5 دقائق',
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n?.autoCancelSubtitle ??
                      'إذا لم يكتمل طلبك خلال 5 دقائق سيُلغى تلقائياً',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    height: 1.35,
                    color: secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: _autoCancel,
            onChanged: (val) {
              setState(() => _autoCancel = val);
              // رنين المنبّه عند كل تبديل حتى يُلاحظ تغيّر الخيار.
              _alarmShakeController.forward(from: 0);
              _scheduleDraftSave();
            },
            activeThumbColor: Colors.white,
            activeTrackColor: accent,
            trackOutlineColor: WidgetStatePropertyAll(
              isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
        ],
      ),
    );
  }

  /// نافذة شرح مسار الطلب — تبقى داخل الكارت نفسه كخاتمة إرشادية قبل زر
  /// الإرسال، بدل كومة نصوص متفرقة فوق النموذج.
  Widget _buildHowToOrderSection(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final steps = <({String title, String body})>[
      (
        title: l10n?.howToOrderStep1Title ?? 'حدّد موقعك على الخريطة',
        body:
            l10n?.howToOrderStep1Body ??
            'اضغط على الخريطة أو زرار موقعي لتحديد مكان العربية بدقة',
      ),
      (
        title: l10n?.howToOrderStep2Title ?? 'اختار العربية واوصف العطل',
        body:
            l10n?.howToOrderStep2Body ??
            'وصف واضح وصور بيخلّوا المزوّد يجيب العدة الصح من أول مرة',
      ),
      (
        title: l10n?.howToOrderStep3Title ?? 'أرسل واختار المزوّد',
        body:
            l10n?.howToOrderStep3Body ??
            'هتشوف المزوّدين القريبين منك وتختار مين يوصل، وبعدها يوصلك عرض سعره',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppColors.iconBlueTile,
                    ),
                  ),
                  child: const Icon(
                    Icons.route_rounded,
                    size: 17,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n?.howToOrderTitle ?? 'إزاي تعمل طلب؟',
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 11),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : AppColors.lightCard,
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _resolveServiceColor(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].title,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          steps[i].body,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            height: 1.5,
                            color: secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitBar(
    BuildContext context,
    bool isDark,
    AppLocalizations? l10n,
  ) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final background =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    final accent = _resolveServiceColor();

    return Container(
      decoration: BoxDecoration(
        color: background.withValues(alpha: 0.97),
        border: Border(top: BorderSide(color: borderColor, width: 0.6)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _submitRequest,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: accent.withValues(alpha: 0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.send_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 9),
                    Text(
                      l10n?.sendRequest ?? 'إرسال الطلب',
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر دائري شفاف داخل الهيدر الداكن (رجوع).
class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.09),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, size: 17, color: Colors.white),
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 38, height: 38),
        padding: EdgeInsets.zero,
      ),
    );
  }
}





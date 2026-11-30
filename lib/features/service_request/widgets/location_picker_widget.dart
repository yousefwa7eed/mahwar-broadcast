import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utils/map_camera_flyer.dart';
import '../../../core/widgets/animated_location_marker.dart';
import '../../../core/widgets/osm_tile_layer.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/services/app_messenger.dart';

class LocationPickerWidget extends StatefulWidget {
  final LatLng? initialLocation;
  final ValueChanged<LatLng> onLocationChanged;
  final bool autoLocate;

  /// لون الخدمة الحالية لتلوين الدبوس وأزرار التحديد.
  final Color accentColor;

  /// هزة خفيفة من موتور الهاتف لحظة تثبيت الموقع (تحديد GPS أو لمسة يدوية).
  final bool hapticFeedback;

  const LocationPickerWidget({
    super.key,
    this.initialLocation,
    required this.onLocationChanged,
    this.autoLocate = false,
    this.accentColor = AppColors.orangePrimary,
    this.hapticFeedback = false,
  });

  @override
  State<LocationPickerWidget> createState() => _LocationPickerWidgetState();
}

class _LocationPickerWidgetState extends State<LocationPickerWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final MapController _mapController;
  late final MapCameraFlyer _flyer;
  late LatLng _selectedLocation;
  bool _isLocating = false;
  double? _accuracyMeters;
  bool _isApproximate = false;

  /// أندرويد 12+: النظام يمنح «موقعاً تقريبياً» فقط — لا فائدة من انتظار
  /// تحديد دقيق؛ نعرض بانر يفتح إعدادات النظام لتفعيل «الموقع الدقيق».
  bool _preciseReduced = false;

  /// متابعة دورية للموقع (كل 5 ثوانٍ) ما دام الاختيار من GPS ولم يلمس
  /// المستخدم الخريطة. أول لمسة يدوية توقف المتابعة نهائيًا — لا يُسحب
  /// الموقع المختار يدويًا من تحت إصبع المستخدم.
  StreamSubscription<Position>? _watch;
  bool _userPicked = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _flyer = MapCameraFlyer(vsync: this, controller: _mapController);
    _selectedLocation = widget.initialLocation ?? const LatLng(30.0444, 31.2357);
    WidgetsBinding.instance.addObserver(this);

    if (widget.autoLocate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _goToCurrentLocation();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watch?.cancel();
    _flyer.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // لا نستهلك GPS والتطبيق في الخلفية؛ ونكمّل المتابعة عند العودة إن كان
    // الاختيار ما زال تابعًا للموقع الحقيقي.
    if (state == AppLifecycleState.paused) {
      _watch?.cancel();
      _watch = null;
    } else if (state == AppLifecycleState.resumed &&
        !_userPicked &&
        widget.autoLocate) {
      // عاد من إعدادات النظام بعد تفعيل «الموقع الدقيق»؟ نعيد التحديد فوراً
      // ليستفيد من الدقة الجديدة بدل انتظار المتابعة الدورية.
      if (_preciseReduced) {
        _goToCurrentLocation();
      } else {
        _startWatching();
      }
    }
  }

  void _startWatching() {
    if (_watch != null) return;
    _watch = LocationService.instance.watch().listen((position) {
      if (!mounted || _userPicked) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() {
        _selectedLocation = location;
        _accuracyMeters = position.accuracy;
        _isApproximate = position.accuracy > 50;
      });
      widget.onLocationChanged(location);
    });
  }

  void _stopWatching() {
    _watch?.cancel();
    _watch = null;
  }

  /// هزة تأكيد لحظة تثبيت الموقع: GPS جديد هزة أوضح، واللمسة اليدوية نقرة
  /// خفيفة. فشل المنصة لا يكسر الاختيار.
  void _hapticLocationSet({bool strong = false}) {
    if (!widget.hapticFeedback) return;
    unawaited(
      (strong ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick())
          .catchError((Object _) {}),
    );
  }

  /// يطلب صلاحية الموقع، ثم يرسم تحديداً سريعاً (آخر موقع معروف حديثاً أو
  /// تحديد شبكي) خلال ثوانٍ، وبالتوازي يستمع للتحديد الدقيق (refinePosition)
  /// الذي يعيد أول تحديد بدقة ≤ 50 م فوراً، وإلا أفضل تحديد خلال 20 ثانية.
  /// يعرض شارة الدقة، وبانر «الموقع تقريبي» مع «تحسين الدقة»، وبانر «الموقع
  /// الدقيق متوقف» (أندرويد 12+) مع زر يفتح إعدادات النظام. الاختيار اليدوي
  /// بالنقر على الخريطة يبقى متاحاً دائماً.
  Future<void> _goToCurrentLocation() async {
    if (_isLocating) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isLocating = true);

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage(l10n?.locationServiceDisabled ??
            'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showMessage(l10n?.locationPermissionDenied ?? 'تم رفض إذن الوصول للموقع');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showMessage(l10n?.locationPermissionPermanentlyDenied ??
            'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق');
        return;
      }

      // أندرويد 12+: لو مُنح «الموقع التقريبي» فقط فلا يوجد تحديد دقيق مهما
      // انتظرنا — نكشفها ونعرض طريق الإعدادات بدل انتظار عبثي.
      final precise = await LocationService.instance.isPreciseLocationGranted();
      if (mounted && precise != null) {
        final reduced = !precise;
        if (reduced != _preciseReduced) {
          setState(() => _preciseReduced = reduced);
        }
      }

      // التحديد الدقيق يعمل بالتوازي مع الرسم السريع أدناه.
      final refineFuture = () async {
        final pre = await LocationService.instance.takePrewarmedRefinedPosition();
        return pre ?? await LocationService.instance.refinePosition();
      }();

      // رسم أولي سريع كي لا تبقى الخريطة على الموقع الافتراضي أثناء الانتظار.
      final quick = await LocationService.instance.getFastPosition();
      if (mounted && quick != null && !_userPicked) {
        _applyPosition(quick);
      }

      final best = await refineFuture;
      if (!mounted) return;

      if (best == null) {
        if (quick == null) {
          _showMessageWithRetry(l10n?.locationTimeoutDelayed ??
              'تعذّر تحديد موقعك. اضغط على الخريطة لتحديد الموضع يدوياً أو أعد المحاولة');
        }
        return;
      }

      if (!_userPicked) {
        final newLocation = LatLng(best.latitude, best.longitude);
        setState(() {
          _selectedLocation = newLocation;
          _accuracyMeters = best.accuracyMeters;
          _isApproximate = best.isApproximate;
        });
        _flyer.flyTo(newLocation, zoom: 16);
        widget.onLocationChanged(newLocation);
        _hapticLocationSet(strong: true);
        // من الآن: العلامة تتابع الموقع الحقيقي كل 5 ثوانٍ حتى يلمس المستخدم
        // الخريطة بنفسه.
        _startWatching();
      }
    } catch (e) {
      _showMessage(l10n?.locationUnavailable ?? 'تعذّر تحديد الموقع الحالي');
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  /// يرسم تحديداً خاماً سريعاً على الخريطة ويُعلم الشاشة الأب؛ تُحدَّث الدقة
  /// لاحقاً عند وصول التحديد الأفضل. لا يُستخدم بعد اختيار يدوي.
  void _applyPosition(Position position) {
    final location = LatLng(position.latitude, position.longitude);
    setState(() {
      _selectedLocation = location;
      _accuracyMeters = position.accuracy;
      _isApproximate = position.accuracy > 50;
    });
    _flyer.flyTo(location, zoom: 16);
    widget.onLocationChanged(location);
  }

  /// يفتح إعدادات التطبيق في النظام لتشغيل «الموقع الدقيق» (أندرويد 12+).
  Future<void> _openSystemSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // فشل فتح الإعدادات لا يكسر الشاشة؛ الاختيار اليدوي يبقى متاحاً.
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    AppMessenger.showToast(
      context,
      message,
    );
  }

  /// رسالة فشل تحديد الموقع مع زر «إعادة المحاولة» يعيد المحاولة فوراً،
  /// دون إجبار المستخدم على أي مسار آخر (يبقى قادراً على النقر على الخريطة).
  void _showMessageWithRetry(String message) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: l10n?.retry ?? 'إعادة المحاولة',
          onPressed: _goToCurrentLocation,
        ),
      ),
    );
  }

  /// بانر عائم فوق زر «موقعي»: تحذير/تنبيه مع إجراء واضح واحد.
  Widget _mapBanner({
    required IconData icon,
    required String text,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Positioned(
      bottom: 56,
      left: 12,
      right: 12,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: widget.accentColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: widget.accentColor, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: widget.accentColor,
                  ),
                ),
              ),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: widget.accentColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  actionLabel,
                  style: const TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 320,
        child: Stack(
          children: [
            // أي لمسة على الخريطة توقف رحلة الكاميرا فوراً حتى تبقى الإيماءة
            // مع المستخدم.
            Listener(
              onPointerDown: (_) => _flyer.cancel(),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _selectedLocation,
                  initialZoom: 15,
                  onMapReady: () {
                    // عند الفتح بلا تحديد تلقائي: عرض بعيد ثم الاقتراب من
                    // الموقع المحدد. مع التحديد التلقائي تبدأ الرحلة عند وصول
                    // أول تحديد فعلي بدل الطيران لموقع افتراضي.
                    if (!widget.autoLocate) {
                      _flyer.flyTo(_selectedLocation);
                    }
                  },
                  onTap: (tapPosition, latLng) {
                    // اختيار يدوي = نهاية المتابعة الدورية: الموقع المختار
                    // قرار المستخدم ولا يُستبدل بموقع GPS بعد الآن.
                    _userPicked = true;
                    _stopWatching();
                    setState(() => _selectedLocation = latLng);
                    _flyer.flyTo(latLng);
                    widget.onLocationChanged(latLng);
                    _hapticLocationSet();
                  },
                ),
                children: [
                  const OsmTileLayer(),
                  AnimatedLocationMarkerLayer(
                    point: _selectedLocation,
                    color: widget.accentColor,
                    icon: Icons.location_pin,
                    size: 40,
                  ),
                ],
              ),
            ),
            // شارة "اضغط على الخريطة..."
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _isLocating
                      ? (l10n?.locatingNow ?? 'جاري تحديد موقعك…')
                      : (l10n?.tapMapToSetLocation ??
                          'اضغط على الخريطة لتحديد الموقع'),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            // شارة دقة الموقع (عند توفرها)
            if (_accuracyMeters != null)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${l10n?.locationAccuracyLabel ?? 'دقة الموقع'} ≈ ${_accuracyMeters!.round()} ${l10n?.m ?? 'م'}',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            // «الموقع الدقيق متوقف» له الأولوية: ما دام النظام يمنح تحديداً
            // تقريبياً فلن يفيد «تحسين الدقة» — الزر يفتح إعدادات التطبيق.
            if (_preciseReduced)
              _mapBanner(
                icon: Icons.gps_off_rounded,
                text: l10n?.preciseLocationOffHint ??
                    'الموقع الدقيق متوقف من إعدادات النظام — التحديد سيبقى تقريبياً حتى تفعّله',
                actionLabel: l10n?.openSettingsButton ?? 'فتح الإعدادات',
                onAction: _openSystemSettings,
              )
            else if (_isApproximate)
              _mapBanner(
                icon: Icons.warning_amber_rounded,
                text: l10n?.approximateLocationWarning ?? 'الموقع تقريبي، قد لا يكون دقيقاً',
                actionLabel: l10n?.refineLocation ?? 'تحسين الدقة',
                onAction: _goToCurrentLocation,
              ),
            Positioned(
              bottom: 12,
              right: 12,
              child: FloatingActionButton.small(
                heroTag: 'locate_me_btn',
                backgroundColor: widget.accentColor,
                onPressed: _isLocating ? null : _goToCurrentLocation,
                child: _isLocating
                    ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
                    : const Icon(Icons.my_location_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
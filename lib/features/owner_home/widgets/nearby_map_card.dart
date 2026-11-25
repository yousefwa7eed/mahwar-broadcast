import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/location_service.dart';
import '../../../core/utils/map_camera_flyer.dart';
import '../../../core/widgets/animated_location_marker.dart';
import '../../../core/widgets/osm_tile_layer.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة خريطة تعرض موقع العميل تحت قسم خدمات الطوارئ.
///
/// عند دخول الرئيسية يُكشف الموقع بوضوح لثانيتين، ثم تخفت الخريطة وتظهر
/// الدعوة «انقر لرؤية الخدمات حواليك». النقر يفتح خريطة المزوّدين الكاملة.
///
/// الموقع يأتي من الشاشة الأب (التي تجلبه مرة واحدة للعنوان) فلا نطلب GPS
/// ثانياً لمجرد المعاينة.
class NearbyMapCard extends StatefulWidget {
  final VoidCallback onTap;

  /// موقع العميل؛ null يعني تعذّر التحديد فتبقى البطاقة مدخلاً للخريطة.
  final LatLng? location;

  /// جارٍ تحديد الموقع الآن — يغيّر أيقونة الحالة فقط.
  final bool isLocating;

  /// يزيد كل مرة تُفتح فيها الرئيسية، فتُعاد دورة الكشف من جديد.
  final int revealTick;

  /// الهامش الأفقي حول البطاقة. المالك يستخدم الافتراضي، والمزوّد يمرّر صفراً
  /// لأن صفحته تضيف هامشها الخاص حول كل الأقسام.
  final double horizontalPadding;

  const NearbyMapCard({
    super.key,
    required this.onTap,
    this.location,
    this.isLocating = false,
    this.revealTick = 0,
    this.horizontalPadding = 20,
  });

  @override
  State<NearbyMapCard> createState() => _NearbyMapCardState();
}

class _NearbyMapCardState extends State<NearbyMapCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const Duration _revealDuration = Duration(seconds: 2);
  static const Duration _fadeDuration = Duration(milliseconds: 600);

  final MapController _mapController = MapController();
  late final MapCameraFlyer _flyer;
  bool _mapReady = false;

  Timer? _revealTimer;
  bool _dimmed = false;

  /// أحدث موقع من المتابعة الدورية — يتقدّم على الموقع الذي مرّرته الشاشة
  /// الأب (يُجلب مرة واحدة عند الإقلاع).
  LatLng? _liveLocation;
  StreamSubscription<Position>? _watch;

  LatLng? get _effectiveLocation => _liveLocation ?? widget.location;

  @override
  void initState() {
    super.initState();
    _flyer = MapCameraFlyer(vsync: this, controller: _mapController);
    WidgetsBinding.instance.addObserver(this);
    if (widget.location != null) {
      _startReveal();
    } else if (!widget.isLocating) {
      // لا موقع ولا تحديد جارٍ (صلاحية مرفوضة مثلاً): نعرض الدعوة فوراً
      // بدل بطاقة صامتة بلا معنى.
      _dimmed = true;
    }
    _startWatching();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الخريطة معاينة؛ لا نستهلك GPS والتطبيق في الخلفية.
    if (state == AppLifecycleState.paused) {
      _watch?.cancel();
      _watch = null;
    } else if (state == AppLifecycleState.resumed) {
      _startWatching();
    }
  }

  void _startWatching() {
    if (_watch != null) return;
    _watch = LocationService.instance.watch().listen((position) {
      if (!mounted) return;
      final next = LatLng(position.latitude, position.longitude);
      final previous = _effectiveLocation;
      setState(() => _liveLocation = next);
      // أول تحديد حقيقي يستحق نقلة واضحة من نقطة البداية (آخر موقع معروف)؛
      // بعد ذلك نحّرّك الكاميرا فقط عند انتقال ملموس (أكثر من ~15 متراً) حتى
      // لا ترتجف الخريطة مع ضجيج GPS الثابت.
      if (_mapReady && (previous == null || _movedEnough(previous, next))) {
        _flyer.flyTo(next, zoom: 15);
      }
    });
  }

  static bool _movedEnough(LatLng? from, LatLng to) {
    if (from == null) return false;
    const metersPerDegree = 111000.0;
    final dLat = (to.latitude - from.latitude).abs() * metersPerDegree;
    // خطوط الطول تقصر باتجاه القطبين؛ القاهرة ~0.85.
    final dLng =
        (to.longitude - from.longitude).abs() * metersPerDegree * 0.85;
    return dLat + dLng > 15;
  }

  @override
  void didUpdateWidget(NearbyMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // إعادة البناء قادمة من الأب، فلا حاجة لـ setState هنا.
    final locationArrived =
        oldWidget.location == null && widget.location != null;
    final locatingFailed =
        oldWidget.isLocating && !widget.isLocating && widget.location == null;

    if (locationArrived || widget.revealTick != oldWidget.revealTick) {
      // الكشف يبدأ حين يصبح هناك موقع فعلي يُرى، لا على بطاقة فارغة.
      _dimmed = false;
      _startReveal();
    } else if (locatingFailed) {
      _revealTimer?.cancel();
      _dimmed = true;
    }

    final moved = widget.location != null &&
        oldWidget.location != widget.location;
    if (moved && _mapReady) {
      _flyer.flyTo(widget.location!, zoom: 15);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watch?.cancel();
    _revealTimer?.cancel();
    _flyer.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _startReveal() {
    _revealTimer?.cancel();
    _revealTimer = Timer(_revealDuration, () {
      if (mounted) setState(() => _dimmed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: widget.horizontalPadding),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        // إطار حول الخريطة: حلقة رقيقة بلون السطح + حد خارجي هادئ.
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              height: 160,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // الخريطة للعرض فقط: اللمس يمرّ للبطاقة كلها فتفتح الخريطة
                  // الكاملة، حتى لو التقطت flutter_map إيماءة النقر.
                  IgnorePointer(child: _buildMapSurface()),
                  // عند الخفوت: تعتيم هادئ يتدرّج من أسفل الفريم (لا نُبهت
                  // الخريطة نفسها) حتى تطفو عليه كلمة الدعوة بلا مقاومة.
                  IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _dimmed ? 1 : 0,
                      duration: _fadeDuration,
                      curve: Curves.easeOut,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0x0A000000),
                              Color(0x24000000),
                              Color(0x52000000),
                            ],
                            stops: [0.0, 0.55, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _dimmed ? 1 : 0,
                          duration: _fadeDuration,
                          curve: Curves.easeOut,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (isDark
                                          ? AppColors.darkSurface
                                          : Colors.white)
                                      .withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.touch_app_outlined,
                                  size: 16,
                                  color: AppColors.orangePrimary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l10n?.ownerMapPreviewHint ??
                                      'انقر لرؤية الخدمات حواليك',
                                  style: TextStyle(
                                    fontFamily: 'Cairo',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

  Widget _buildMapSurface() {
    final location = _effectiveLocation;
    // قبل وصول التحديد: نرسم البلاطات فورًا حول آخر موقع عرفه التطبيق بدل
    // انتظار GPS. لا نستخدم مدينة افتراضية — البطاقة تُقرأ كـ«موقعك»، فرسم
    // مكان آخر مضلّل. بلا موقع معروف إطلاقًا نبقي أيقونة الحالة كما هي.
    final center = location ?? _startingLocation;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (center == null) {
      return Container(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        alignment: Alignment.center,
        child: Icon(
          widget.isLocating
              ? Icons.location_searching_rounded
              : Icons.location_off_outlined,
          size: 32,
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      );
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: location == null ? 14 : 15,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
        // عند فتح الرئيسية: تبدأ الكاميرا قريبة ثم تُعيد الكشف بحركة
        // بعيد ← انزلاق ← اقتراب على موقع العميل.
        onMapReady: () {
          _mapReady = true;
          if (location != null) _flyer.flyTo(location, zoom: 15);
        },
      ),
      children: [
        // كامل البطاقة تفتح خريطة المزوّدين، فإعادة المحاولة هنا بلا معنى —
        // الرسالة تظهر فقط إن فشلت البلاطات، بلا زر داخلي يصطدم بالنقر.
        const OsmTileLayer(allowRetry: false),
        // العلامة تظهر فقط عند معرفة الموقع فعلًا، حتى لا تدّعي دقة لا نملكها.
        if (location != null)
          AnimatedLocationMarkerLayer(
            point: location,
            color: AppColors.orangePrimary,
            icon: Icons.location_on_rounded,
            size: 44,
            // معاينة ساكنة غير تفاعلية: نُبقي الانزلاق بين المواقع فقط بلا
            // نبضة دائمة داخل صفحة تُمرَّر — الحركة الدائمة تسحب العين هنا.
            pulse: false,
          ),
      ],
    );
  }

  /// آخر موقع عرفه التطبيق محليًا (بلا طلب GPS) — يُرسم عليه فورًا قبل وصول
  /// التحديد الجديد.
  LatLng? get _startingLocation {
    final cached = LocationService.instance.cachedPosition;
    return cached == null ? null : LatLng(cached.latitude, cached.longitude);
  }
}

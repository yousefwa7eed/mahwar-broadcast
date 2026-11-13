import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/map_camera_flyer.dart';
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

  const NearbyMapCard({
    super.key,
    required this.onTap,
    this.location,
    this.isLocating = false,
    this.revealTick = 0,
  });

  @override
  State<NearbyMapCard> createState() => _NearbyMapCardState();
}

class _NearbyMapCardState extends State<NearbyMapCard>
    with SingleTickerProviderStateMixin {
  static const Duration _revealDuration = Duration(seconds: 2);
  static const Duration _fadeDuration = Duration(milliseconds: 600);

  final MapController _mapController = MapController();
  late final MapCameraFlyer _flyer;
  bool _mapReady = false;

  Timer? _revealTimer;
  bool _dimmed = false;

  @override
  void initState() {
    super.initState();
    _flyer = MapCameraFlyer(vsync: this, controller: _mapController);
    if (widget.location != null) {
      _startReveal();
    } else if (!widget.isLocating) {
      // لا موقع ولا تحديد جارٍ (صلاحية مرفوضة مثلاً): نعرض الدعوة فوراً
      // بدل بطاقة صامتة بلا معنى.
      _dimmed = true;
    }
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
    final location = widget.location;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (location == null) {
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
        initialCenter: location,
        initialZoom: 15,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
        // عند فتح الرئيسية: تبدأ الكاميرا قريبة ثم تُعيد الكشف بحركة
        // بعيد ← انزلاق ← اقتراب على موقع العميل.
        onMapReady: () {
          _mapReady = true;
          _flyer.flyTo(location, zoom: 15);
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.mahwar.app',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: location,
              width: 44,
              height: 44,
              child: const Icon(
                Icons.location_on_rounded,
                color: AppColors.orangePrimary,
                size: 44,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

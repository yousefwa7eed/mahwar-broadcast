import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/models/provider_details.dart';
import '../../core/services/location_service.dart';
import '../../core/services/provider_verification_service.dart';
import '../../core/utils/distance.dart';
import '../../core/utils/distance_format.dart';
import '../../core/utils/map_camera_flyer.dart';
import '../../core/utils/map_launcher.dart';
import '../../core/widgets/osm_tile_layer.dart';
import '../../core/widgets/verified_badge.dart';
import '../../l10n/app_localizations.dart';
import 'provider_map_appearance.dart';
import 'widgets/provider_map_pin.dart';
import 'widgets/provider_map_settings_sheet.dart';
import 'widgets/provider_map_sheet.dart';
import '../provider_selection/map_providers_params.dart';
import '../../core/services/app_messenger.dart';

/// خريطة الخدمات: الورش المعروضة على خريطة واحدة، حول العميل.
///
/// البيانات من `get_map_providers`: إحداثيات **موقع الورشة** (وليست نبضة GPS
/// الحيّة)، وتستبعد مزوّدي الطوارئ فقط ومزوّدي الورشة بلا موقع محدد — فما
/// يظهر هنا هو ما يستطيع العميل التوجه إليه فعلاً.
class ProvidersMapScreen extends StatefulWidget {
  final double maxDistanceMeters;

  /// افتراضيًا بلا حد مسافة: المزوّد يستحق الظهور على الخريطة بشروطه
  /// (ورشة + وحدة نشطة) مهما كان بعيدًا عن العميل.
  const ProvidersMapScreen({
    super.key,
    this.maxDistanceMeters = noDistanceLimitMeters,
  });

  @override
  State<ProvidersMapScreen> createState() => _ProvidersMapScreenState();
}

class _ProvidersMapScreenState extends State<ProvidersMapScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;
  final MapController _mapController = MapController();

  /// صاحب الحساب: ورشته تظهر على الخريطة أيضاً (كي يجد نفسه بين من يعملون
  /// حوله)، لكنها تُعرض باسم «ورشتك» وتفتح ملفه العام بدل شاشة العميل.
  String? get _myUserId => _client.auth.currentUser?.id;
  late final MapCameraFlyer _flyer;

  List<ProviderDetails> _providers = const [];
  Map<String, String> _serviceNames = {};
  List<MapEntry<String, String>> _serviceOptions = const [];
  String? _serviceFilter;
  LatLng? _myLocation;
  bool _isLoading = true;
  bool _fetching = false;
  bool _mapReady = false;
  bool _showList = false;
  String? _error;
  StreamSubscription<Position>? _watch;

  /// بروز علامة المزوّد المحفوظ محليًا — يُستخدم في معاينة شاشة الإعدادات
  /// فقط، ولا يُرسل للخادم ولا يغيّر شكل العلامات عند أي عميل.
  MapPinProminence _prominence = MapPinProminence.balanced;

  @override
  void initState() {
    super.initState();
    _flyer = MapCameraFlyer(
      vsync: this,
      controller: _mapController,
      // رحلة أطول من بقية الشاشات: هذه صفحة استعراض، والحركة البطيئة تُقرأ
      // كتنقّل مقصود بدل قفزة موضع.
      duration: const Duration(milliseconds: 1800),
    );
    WidgetsBinding.instance.addObserver(this);
    _loadServiceNames();
    _startWatching();
    // التحميل الأول بعد أول إطار: `_load` يقرأ `AppLocalizations.of(context)`
    // وقراءة وراثة السياق قبل اكتمال initState ترمي استثناءً يُترك الشاشة
    // عالقة على دوّار التحميل (الاستثناء يقع قبل try فلا يُطفأ `_isLoading`).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _load();
        unawaited(_loadProminence());
      }
    });
  }

  Future<void> _loadProminence() async {
    final value = await ProviderMapAppearanceStore.read();
    if (mounted) setState(() => _prominence = value);
  }

  Future<void> _openMapSettings() {
    return showProviderMapSettingsSheet(
      context,
      initialProminence: _prominence,
      onProminenceChanged: (value) {
        if (mounted) setState(() => _prominence = value);
        unawaited(ProviderMapAppearanceStore.write(value));
      },
    );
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
    // موقع المزوّدين يتغيّر باستمرار — نعيد الجلب بهدوء عند العودة للتطبيق،
    // ونوقف متابعة GPS أثناء الخلفية (بطارية) ونستأنفها عند العودة.
    if (state == AppLifecycleState.paused) {
      _watch?.cancel();
      _watch = null;
    } else if (state == AppLifecycleState.resumed) {
      _startWatching();
      if (!_isLoading) _load(silent: true);
    }
  }

  /// موقع المستخدم يتحدّث كل 5 ثوانٍ ما دامت الشاشة مفتوحة. العلامة تتحرك
  /// فقط — لا نعيد تمركز الكاميرا (قد يكون المستخدم يتصفح مكانًا آخر، وزر
  /// «العودة لموقعي» يبقى القرار الصريح).
  void _startWatching() {
    if (_watch != null) return;
    _watch = LocationService.instance.watch().listen((position) {
      if (!mounted) return;
      setState(() {
        _myLocation = LatLng(position.latitude, position.longitude);
      });
    });
  }

  Future<void> _loadServiceNames() async {
    try {
      final response = await _client.from('service_types').select('id, name_ar');
      final names = {
        for (final row in response)
          row['id'] as String: row['name_ar'] as String? ?? row['id'] as String,
      };
      final options = names.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      if (!mounted) return;
      setState(() {
        _serviceNames = names;
        _serviceOptions = options;
      });
    } catch (_) {}
  }

  Future<void> _load({bool silent = false}) async {
    if (_fetching || !mounted) return;
    _fetching = true;

    final l10n = AppLocalizations.of(context);
    try {
      if (!silent) {
        setState(() {
          _isLoading = true;
          _error = null;
        });
      }

      final position = await LocationService.instance.getCurrentPosition();
      if (!mounted) return;
      if (position == null) {
        setState(() {
          _error =
              l10n?.providersMapLocationFailed ??
              'تعذّر تحديد موقعك. فعّل خدمة الموقع ثم أعد المحاولة.';
          _isLoading = false;
        });
        return;
      }

      final origin = LatLng(position.latitude, position.longitude);
      final response = await _client.rpc(
        'get_map_providers',
        params: buildMapProvidersParams(
          userLat: origin.latitude,
          userLng: origin.longitude,
          serviceFilter: _serviceFilter,
          maxDistanceMeters: widget.maxDistanceMeters,
        ),
      );

      final providers = (response as List)
          .map(
            (json) =>
                ProviderDetails.fromJson(Map<String, dynamic>.from(json as Map)),
          )
          .where((p) => p.latitude != 0 || p.longitude != 0)
          .toList();

      unawaited(
        ProviderVerificationService.instance
            .ensureLoaded(providers.map((p) => p.providerId))
            .then((_) {
              if (mounted) setState(() {});
            }),
      );

      if (!mounted) return;
      setState(() {
        _myLocation = origin;
        _providers = providers;
        _isLoading = false;
        _error = null;
      });
      _fitCamera();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            l10n?.providersMapLoadFailed ??
            'تعذّر تحميل المزوّدين على الخريطة.';
        _isLoading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  /// مركز الخريطة قبل وصول التحديد: آخر موقع عرفه التطبيق، وإلا القاهرة —
  /// تظهر البلاطات فوراً بدل سبينر ينتظر GPS حتى 10 ثوانٍ. الكاميرا تُطابَق
  /// على التحديد الحقيقي أول ما يصل.
  LatLng get _startingCenter {
    final cached = LocationService.instance.cachedPosition;
    if (cached != null) return LatLng(cached.latitude, cached.longitude);
    return const LatLng(30.0444, 31.2357);
  }

  double get _startingZoom =>
      _myLocation != null || LocationService.instance.cachedPosition != null
          ? 14
          : 12;

  /// يُلائم الكاميرا مع المستخدم وكل المزوّدين الظاهرين.
  void _fitCamera() {
    final origin = _myLocation;
    if (!_mapReady || origin == null) return;
    final points = [
      origin,
      ..._providers.map((p) => LatLng(p.latitude, p.longitude)),
    ];
    if (!_hasSpread(points)) {
      _flyer.flyTo(origin, zoom: 14);
      return;
    }
    _flyer.flyTo(
      origin,
      fit: CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.fromLTRB(56, 96, 56, 140),
        maxZoom: 16,
      ),
    );
  }

  /// هل النقاط متباعدة فعلًا؟ حدود بنقطة واحدة (أو نقاط متطابقة) تُنتج
  /// تكبيرًا غير معرّف، فنكتفي بالتمركز اليدوي بدلًا من fitCamera.
  bool _hasSpread(List<LatLng> points) {
    if (points.length < 2) return false;
    final first = points.first;
    return points.any(
      (p) =>
          (p.latitude - first.latitude).abs() > 1e-6 ||
          (p.longitude - first.longitude).abs() > 1e-6,
    );
  }

  void _onFilterSelected(String? serviceId) {
    if (_serviceFilter == serviceId || _fetching) return;
    setState(() => _serviceFilter = serviceId);
    _load(silent: true);
  }

  Future<void> _openDirections(ProviderDetails p) async {
    final l10n = AppLocalizations.of(context);
    final opened = await MapLauncher.openDirections(
      latitude: p.latitude,
      longitude: p.longitude,
    );
    if (!opened && mounted) {
      AppMessenger.showToast(
        context,
        l10n?.noMapAppsAvailable ??
                'لا توجد تطبيقات خرائط متاحة على جهازك',
        background: AppColors.error,
      );
    }
  }

  void _recenter() {
    final origin = _myLocation;
    if (origin == null) return;
    _flyer.flyTo(origin, zoom: 15);
  }

  /// تكبير/تصغير بخطوة واحدة حول منتصف الكاميرا الحالي.
  void _zoomBy(double delta) {
    _flyer.cancel();
    try {
      final camera = _mapController.camera;
      final zoom = (camera.zoom + delta)
          .clamp(camera.minZoom ?? 4, camera.maxZoom ?? 18)
          .toDouble();
      _mapController.move(camera.center, zoom);
    } catch (_) {
      // الخريطة غير مبنية (وضع القائمة) — لا شيء.
    }
  }

  Widget _zoomButton({
    required bool isDark,
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark ? AppColors.darkCard : Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.2),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 21, color: AppColors.orangePrimary),
          ),
        ),
      ),
    );
  }

  Widget _markerStatusDot(ProviderDetails p) {
    final color = p.isBusy
        ? const Color(0xFFF5A623)
        : p.isOnline
        ? AppColors.success
        : const Color(0xFF9E9E9E);
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    // زر إعدادات الخريطة للمزوّد فقط: نسبة ظهوره وبروز علامته — إعدادات
    // محلية لا تغيّر ما يراه العميل.
    final isProvider = context.select<ProfileCubit, bool>(
      (cubit) =>
          cubit.state is ProfileLoaded &&
          (cubit.state as ProfileLoaded).profile.role == 'provider',
    );

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.providersMapTitle ?? 'المزوّدون حولك',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
        actions: [
          if (isProvider)
            IconButton(
              tooltip:
                  l10n?.providerMapSettingsTooltip ?? 'إعدادات الخريطة',
              icon: Icon(
                Icons.tune_rounded,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              onPressed: _openMapSettings,
            ),
          IconButton(
            tooltip: _showList
                ? (l10n?.providersMapMapView ?? 'خريطة')
                : (l10n?.providersMapListView ?? 'قائمة'),
            icon: Icon(
              _showList
                  ? Icons.map_outlined
                  : Icons.view_agenda_outlined,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            onPressed: () => setState(() => _showList = !_showList),
          ),
          IconButton(
            tooltip: l10n?.providersMapRefresh ?? 'تحديث',
            icon: Icon(
              Icons.refresh_rounded,
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
            onPressed: _isLoading ? null : () => _load(),
          ),
        ],
      ),
      // الخريطة تُبنى فوراً: انتظار التحديد (حتى 10 ثوانٍ) خلف دوّار تحميل
      // يجعل الفتح يبدو معطلاً، بينما بلاطات المكان نفسه تُحمَّل مسبقاً.
      // لا نعرض سبينر للقائمة إلا لأنها بيانات تحل مكان الخريطة.
      body: _error != null
          ? _buildError(isDark)
          : Column(
              children: [
                _buildFilterBar(isDark),
                Expanded(
                  child: _showList
                      ? (_isLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.orangePrimary,
                              ),
                            )
                          : _buildProviderList(isDark))
                      : _buildMap(isDark),
                ),
              ],
            ),
    );
  }

  /// شريط فلترة الخدمات فوق الخريطة — «الكل» + أنواع الخدمات المفروزة
  /// أبجديًا. الفلترة على الخادم عبر `service_filter` في نفس الـ RPC.
  Widget _buildFilterBar(bool isDark) {
    if (_serviceOptions.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final entries = <MapEntry<String?, String>>[
      MapEntry(null, l10n?.providersMapFilterAll ?? 'الكل'),
      ..._serviceOptions.map(
        (option) => MapEntry<String?, String>(option.key, option.value),
      ),
    ];

    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final entry = entries[index];
          final selected = _serviceFilter == entry.key;
          return GestureDetector(
            onTap: () => _onFilterSelected(entry.key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.orangePrimary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected
                      ? AppColors.orangePrimary
                      : secondary.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                entry.value,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? AppColors.orangePrimary : secondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildError(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.location_off_rounded, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                height: 1.6,
                color: secondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _load(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
              ),
              child: Text(
                l10n?.retry ?? 'إعادة المحاولة',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final origin = _myLocation;
    final points = [
      ?origin,
      ..._providers.map((p) => LatLng(p.latitude, p.longitude)),
    ];
    // يكفي أن تكون هناك نتيجة سابقة؛ التحديث اليدوي لا يُخفي العدّاد.
    final hasData = !(_isLoading && _providers.isEmpty);

    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _flyer.cancel(),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: origin ?? _startingCenter,
                // زووم أوسع قبل معرفة الموقع: بلاطات أقل حتى يصل التحديد
                // وتُطابق الكاميرا عليه وعلى المزوّدين.
                initialZoom: _startingZoom,
                minZoom: 4,
                maxZoom: 18,
                initialCameraFit: origin != null && _hasSpread(points)
                    ? CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(points),
                        padding: const EdgeInsets.fromLTRB(56, 96, 56, 140),
                        maxZoom: 16,
                      )
                    : null,
                // عند الفتح: بعيد ← انزلاق ← اقتراب على موقعك والمزوّدين.
                onMapReady: () {
                  _mapReady = true;
                  _fitCamera();
                },
              ),
            children: [
              const OsmTileLayer(),
              MarkerLayer(
                markers: [
                  if (origin != null)
                    Marker(
                    point: origin,
                    width: 44,
                    height: 44,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.orangePrimary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  ..._providers.map(
                    (p) => Marker(
                      point: LatLng(p.latitude, p.longitude),
                      width: 124,
                      height: 88,
                      child: ProviderMapPin(
                        label: p.providerId == _myUserId
                            ? (l10n?.providersMapSelfWorkshop ?? 'ورشتك')
                            : (p.workshopName.isNotEmpty
                                  ? p.workshopName
                                  : p.fullName),
                        avatarId: p.avatarId,
                        avatarUrl: p.avatarUrl,
                        services: p.services,
                        isOnline: p.isOnline,
                        isBusy: p.isBusy,
                        onTap: () => _showProviderSheet(p),
                      ),
                    ),
                  ),
                ],
              ),
              ],
            ),
          ),
        ),

        // عدّاد المزوّدين المتاحين — يظهر بعد وصول البيانات فقط، حتى لا تقرأ
        // «لا يوجد مزودون» أثناء التحميل وكأنها نتيجة نهائية.
        if (hasData)
          Positioned(
          top: 8,
          left: 16,
          right: 16,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 16,
                    color: AppColors.orangePrimary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      _providers.isEmpty
                          ? (l10n?.noNearbyProviders ?? 'لا يوجد مزودون متاحون قريباً')
                          : (l10n?.providersMapCount(_providers.length) ??
                                'متاح الآن: ${_providers.length} مزوّد'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (hasData && _providers.isEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 84,
            child: _buildEmptyCard(isDark),
          ),

        // العودة لموقع المستخدم
        Positioned(
          right: 16,
          bottom: 16,
          child: FloatingActionButton.small(
            heroTag: 'providers-map-recenter',
            tooltip: l10n?.providersMapRecenter ?? 'العودة لموقعي',
            backgroundColor: isDark ? AppColors.darkCard : Colors.white,
            foregroundColor: AppColors.orangePrimary,
            onPressed: _myLocation == null ? null : _recenter,
            child: const Icon(Icons.my_location_rounded),
          ),
        ),

        // تكبير/تصغير — بديل واضح عن قرصة الإصبع على شاشة استعراض.
        Positioned(
          left: 16,
          bottom: 16,
          child: Column(
            children: [
              _zoomButton(
                isDark: isDark,
                tooltip: l10n?.providersMapZoomIn ?? 'تكبير',
                icon: Icons.add_rounded,
                onTap: () => _zoomBy(1),
              ),
              const SizedBox(height: 8),
              _zoomButton(
                isDark: isDark,
                tooltip: l10n?.providersMapZoomOut ?? 'تصغير',
                icon: Icons.remove_rounded,
                onTap: () => _zoomBy(-1),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// عرض قائمة بدل الخريطة: نفس المزوّدين مرتّبين كما هم، وبطاقة لكل مزوّد
  /// بمسافته وتقييمه وخدماته — بدون خريطة لمن يفضّل القراءة على المسح.
  Widget _buildProviderList(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    if (_providers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                l10n?.providersMapEmpty ??
                    'لا يوجد مزوّدون متاحون حاليًا — جرّب تحديث الخريطة بعد قليل',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  height: 1.6,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n?.mapEmergencyProvidersNote ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  height: 1.5,
                  color: secondary.withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _providers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final p = _providers[index];
        final name =
            p.workshopName.isNotEmpty ? p.workshopName : p.fullName;
        final services = p.services
            .map((s) => _serviceNames[s] ?? s)
            .take(3)
            .join(' • ');
        return Material(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _showProviderSheet(p),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipOval(
                        child: SizedBox(
                          width: 52,
                          height: 52,
                          child: providerMapAvatarFace(
                            avatarId: p.avatarId,
                            avatarUrl: p.avatarUrl,
                            size: 52,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 1,
                        child: _markerStatusDot(p),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Zain',
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: primary,
                                ),
                              ),
                            ),
                            if (ProviderVerificationService.instance
                                .isVerified(p.providerId)) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(size: 15),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                p.ratingLabel(l10n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11.5,
                                  color: secondary,
                                ),
                              ),
                            ),
                            if (p.distanceMeters != null) ...[
                              const SizedBox(width: 8),
                              Icon(
                                Icons.location_on_outlined,
                                size: 13,
                                color: secondary,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                formatApproxDistance(
                                  p.distanceMeters,
                                  meterUnit: l10n?.m ?? 'م',
                                  kmUnit: l10n?.km ?? 'كم',
                                ),
                                style: TextStyle(
                                  fontFamily: 'Cairo',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: secondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (services.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            services,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 11,
                              color: AppColors.orangePrimary,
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
                    color: secondary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyCard(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off_rounded, color: AppColors.orangePrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.providersMapEmpty ??
                      'لا يوجد مزوّدون متاحون حاليًا — جرّب تحديث الخريطة بعد قليل',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    height: 1.5,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n?.mapEmergencyProvidersNote ?? '',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11,
                    height: 1.5,
                    color: secondary.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// بطاقة المزوّد (الملف/الاتجاهات) تعيش في `widgets/provider_map_sheet.dart`
  /// كي تُعرض وتُختبر وحدها؛ هنا نمرر البيانات والإجراءين فقط.
  ///
  /// ورشة صاحب الحساب له مسار مختلف: «عرض التفاصيل» شاشة عميل (فيها اتصال
  /// وحظر)، فلا يصح أن تفتح على نفسه — تُفتح ملفه العام بدلاً منها.
  Future<void> _showProviderSheet(ProviderDetails p) {
    final isSelf = p.providerId == _myUserId;
    return showProviderMapSheet(
      context,
      provider: p,
      serviceNames: _serviceNames,
      isSelf: isSelf,
      isVerified: ProviderVerificationService.instance.isVerified(
        p.providerId,
      ),
      onViewProfile: () async {
        if (isSelf) {
          await context.push<bool>('/provider/profile?providerId=${p.providerId}');
          return;
        }
        final blocked = await context.push<bool>(
          '/request/provider-details?providerId=${p.providerId}',
          extra: p,
        );
        if (blocked == true && mounted) {
          await _load(silent: true);
        }
      },
      onDirections: () => _openDirections(p),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/app_colors.dart';
import '../../core/models/order.dart';
import '../../core/services/server_clock.dart';
import '../../core/utils/distance.dart';
import '../../core/utils/distance_format.dart';
import '../../core/utils/map_camera_flyer.dart';
import '../../core/utils/map_launcher.dart';
import '../../core/utils/supabase_time.dart';
import '../../l10n/app_localizations.dart';
import '../../core/services/app_messenger.dart';

/// شاشة الخريطة الكاملة التي يفتحها المزوّد من صفحة تقديم عرض السعر.
/// تُظهر موقع العميل وموقع المزوّد (الورشة أو الموقع الحالي عبر GPS) معاً،
/// مع الخط المستقيم بينهما والمسافة التقريبية، وزر لفتح مسار في تطبيق الخرائط
/// حتى يستطيع المزوّد تحديد الوقت المتوقع للوصول إلى العميل.
class ProviderLocationMapScreen extends StatefulWidget {
  final String orderId;

  const ProviderLocationMapScreen({super.key, required this.orderId});

  @override
  State<ProviderLocationMapScreen> createState() =>
      _ProviderLocationMapScreenState();
}

class _ProviderLocationMapScreenState extends State<ProviderLocationMapScreen>
    with SingleTickerProviderStateMixin {
  final SupabaseClient _client = Supabase.instance.client;
  final MapController _mapController = MapController();
  late final MapCameraFlyer _flyer;

  Order? _order;
  LatLng? _workshopLocation;
  LatLng? _gpsLocation;
  bool _isLoading = true;
  bool _isLocating = false;
  String? _error;

  // موقع العميل اللحظي (نداء النجدة فقط): يُقرأ من order_live_locations ويُحدَّث
  // عبر Realtime. RLS يسمح للمزوّد بالقراءة فقط بعد التأكيد.
  LatLng? _customerLive;
  DateTime? _customerLiveAt;
  RealtimeChannel? _liveChannel;
  Timer? _liveClock;

  LatLng? get _providerPosition => _gpsLocation ?? _workshopLocation;

  LatLng? get _customerLocation {
    final live = _customerLive;
    if (live != null) return live;
    final o = _order;
    if (o == null) return null;
    return LatLng(o.latitude, o.longitude);
  }

  bool get _hasLiveLocation => _customerLive != null;

  @override
  void initState() {
    super.initState();
    _flyer = MapCameraFlyer(vsync: this, controller: _mapController);
    _loadData();
  }

  @override
  void dispose() {
    _liveClock?.cancel();
    final channel = _liveChannel;
    if (channel != null) {
      unawaited(_client.removeChannel(channel));
    }
    _flyer.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final orderRes = await _client
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .single();
      final order = Order.fromJson(orderRes);

      LatLng? workshop;
      final userId = _client.auth.currentUser?.id;
      if (userId != null) {
        try {
          final provider = await _client
              .from('providers')
              .select('latitude, longitude')
              .eq('id', userId)
              .maybeSingle();
          if (provider != null) {
            workshop = LatLng(
              (provider['latitude'] as num).toDouble(),
              (provider['longitude'] as num).toDouble(),
            );
          }
        } catch (_) {
          // الموقع الحالي للورشة غير متاح — لا يمنع عرض خريطة العميل
        }
      }

      if (mounted) {
        setState(() {
          _order = order;
          _workshopLocation = workshop;
          _isLoading = false;
        });
      }
      if (order.isSos && order.status == OrderStatus.confirmed) {
        _startLiveLocation(order.id);
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        setState(() {
          _error = l10n?.mapLoadFailed(e.toString()) ??
              'تعذّر تحميل بيانات الخريطة: $e';
          _isLoading = false;
        });
      }
    }
  }

  /// يبدأ تتبّع موقع العميل اللحظي لنداء نجدة مقبول: قراءة أولية ثم بثّ
  /// Realtime. الصف يُحذف خادمياً بمجرد خروج الطلب من confirmed، فاختفاء
  /// الحدث DELETE يعيد الخريطة لموقع الطلب الأصلي.
  void _startLiveLocation(String orderId) {
    unawaited(_readLiveLocation(orderId));

    _liveChannel = _client
        .channel('sos-order-live-$orderId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_live_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'order_id',
            value: orderId,
          ),
          callback: (payload) {
            if (!mounted) return;
            if (payload.eventType == PostgresChangeEvent.delete) {
              setState(() {
                _customerLive = null;
                _customerLiveAt = null;
              });
              return;
            }
            _applyLiveRow(payload.newRecord);
          },
        )
        .subscribe();

    _liveClock = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || _customerLiveAt == null) return;
      setState(() {});
    });
  }

  Future<void> _readLiveLocation(String orderId) async {
    try {
      final row = await _client
          .from('order_live_locations')
          .select('latitude, longitude, updated_at')
          .eq('order_id', orderId)
          .maybeSingle();
      if (!mounted || row == null) return;
      _applyLiveRow(row);
    } catch (_) {
      // لا صف بعد (لم يرسل العميل موقعه) — تصل أول رسالة عبر Realtime.
    }
  }

  void _applyLiveRow(Map<String, dynamic> row) {
    final lat = (row['latitude'] as num?)?.toDouble();
    final lng = (row['longitude'] as num?)?.toDouble();
    if (lat == null || lng == null) return;
    final isFirstLiveFix = _customerLive == null;
    setState(() {
      _customerLive = LatLng(lat, lng);
      _customerLiveAt = parseSupabaseTimestamp(row['updated_at']);
    });
    // الطيران عند أول وصول لموقع العميل اللحظي فقط؛ التحديثات الدورية بعدها
    // تتحرك بها العلامة نفسها بلا سحب متكرر للكاميرا من تحت يد المزوّد.
    if (isFirstLiveFix) _flyToOverview();
  }

  /// هدف الكاميرا: موقع العميل، ومع فتح المزوّد على الخريطة يظهر الاثنان
  /// داخل مساحة مريحة.
  void _flyToOverview() {
    final customer = _customerLocation;
    if (customer == null) return;
    final provider = _providerPosition;
    if (provider == null) {
      _flyer.flyTo(customer, zoom: 16);
      return;
    }
    _flyer.flyTo(
      customer,
      fit: CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([customer, provider]),
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
    );
  }

  double? _distanceMeters() {
    final customer = _customerLocation;
    final provider = _providerPosition;
    if (customer == null || provider == null) return null;
    return distanceMeters(
      customer.latitude,
      customer.longitude,
      provider.latitude,
      provider.longitude,
    );
  }

  String _formatDistance(double meters) {
    final l10n = AppLocalizations.of(context);
    return formatApproxDistance(
      meters,
      meterUnit: l10n?.m ?? 'م',
      kmUnit: l10n?.km ?? 'كم',
    );
  }

  Future<void> _openInMaps() async {
    final l10n = AppLocalizations.of(context);
    final provider = _providerPosition;
    final customer = _customerLocation;
    if (provider == null || customer == null) return;

    final opened = await MapLauncher.openDirections(
      latitude: customer.latitude,
      longitude: customer.longitude,
      originLatitude: provider.latitude,
      originLongitude: provider.longitude,
    );
    if (!opened) {
      _showMessage(l10n?.noMapAppsAvailable ??
          'لا توجد تطبيقات خرائط متاحة على جهازك');
    }
  }

  Future<void> _locateCurrentPosition() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _isLocating = true);

    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showMessage(l10n?.enableLocationService ??
            'يرجى تفعيل خدمة الموقع (GPS) من إعدادات جهازك');
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showMessage(l10n?.locationPermissionDenied ??
              'تم رفض إذن الوصول للموقع');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showMessage(l10n?.locationPermissionDeniedForever ??
            'إذن الموقع مرفوض بشكل دائم، يرجى تفعيله من إعدادات التطبيق');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );

      if (mounted) {
        setState(() {
          _gpsLocation = LatLng(position.latitude, position.longitude);
        });
        _flyToOverview();
      }
    } catch (_) {
      _showMessage(l10n?.locationDetectFailed ?? 'تعذّر تحديد الموقع الحالي');
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    AppMessenger.showToast(
      context,
      message,
    );
  }

  /// عمر آخر تحديث لموقع العميل — يُقرأ ضد ساعة الخادم لا ساعة الجهاز.
  String? _liveUpdatedLabel(AppLocalizations? l10n) {
    final at = _customerLiveAt;
    if (at == null) return null;
    final diff = ServerClock.instance.now.difference(at.toUtc());
    final seconds = diff.isNegative ? 0 : diff.inSeconds;
    if (seconds < 60) {
      return l10n?.sosLiveUpdatedNow ?? 'آخر تحديث الآن';
    }
    final minutes = diff.inMinutes;
    return l10n?.sosLiveUpdatedMinutes(minutes) ??
        'آخر تحديث قبل $minutes دقيقة';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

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
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          l10n?.accessMapTitle ?? 'خريطة الوصول',
          style: TextStyle(
            fontFamily: 'Zain',
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.orangePrimary),
            )
          : _error != null
              ? _buildError(isDark)
              : _buildMap(isDark),
    );
  }

  Widget _buildError(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(bool isDark) {
    final l10n = AppLocalizations.of(context);
    final customer = _customerLocation;
    if (customer == null) {
      return _buildError(isDark);
    }

    final provider = _providerPosition;
    final points = [customer, ?provider];
    final hasProvider = provider != null;
    final distance = _distanceMeters();

    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            onPointerDown: (_) => _flyer.cancel(),
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: customer,
                initialZoom: 14,
                initialCameraFit: hasProvider
                    ? CameraFit.bounds(
                        bounds: LatLngBounds.fromPoints(points),
                        padding: const EdgeInsets.all(48),
                        maxZoom: 16,
                      )
                    : null,
                // عند الفتح: بعيد ← انزلاق ← اقتراب على موقع العميل وموقعك.
                onMapReady: () => WidgetsBinding.instance
                    .addPostFrameCallback((_) => _flyToOverview()),
              ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.mahwar.app',
              ),
              if (hasProvider)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [provider, customer],
                      strokeWidth: 3,
                      color: AppColors.orangePrimary,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: customer,
                    width: 150,
                    height: 64,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildMarkerLabel(
                            _hasLiveLocation
                                ? (l10n?.sosLiveLocationLabel ??
                                      'موقع العميل الآن')
                                : (l10n?.customerLocationLabel ?? 'موقع العميل'),
                            _hasLiveLocation ? AppColors.sosBlue : AppColors.error,
                            isDark),
                        Icon(
                          Icons.location_on_rounded,
                          color: _hasLiveLocation
                              ? AppColors.sosBlue
                              : AppColors.error,
                          size: 34,
                        ),
                      ],
                    ),
                  ),
                  if (hasProvider)
                    Marker(
                      point: provider,
                      width: 150,
                      height: 64,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildMarkerLabel(
                              l10n?.yourLocationLabel ?? 'موقعك',
                              AppColors.success,
                              isDark),
                          const Icon(
                            Icons.location_on_rounded,
                            color: AppColors.success,
                            size: 34,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.straighten_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    distance != null
                        ? (l10n?.approxDistanceToCustomer(
                                _formatDistance(distance)) ??
                            'المسافة التقريبية عن العميل: ${_formatDistance(distance)}')
                        : (l10n?.customerLocationLabel ?? 'موقع العميل'),
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_liveUpdatedLabel(l10n) != null)
          Positioned(
            top: 56,
            left: 12,
            right: 12,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.sosBlue.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.sensors_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _liveUpdatedLabel(l10n)!,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 16,
          child: _buildBottomPanel(isDark, hasProvider),
        ),
      ],
    );
  }

  Widget _buildMarkerLabel(String text, Color color, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'Cairo',
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _buildBottomPanel(bool isDark, bool hasProvider) {
    final l10n = AppLocalizations.of(context);
    final distance = _distanceMeters();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildLegendItem(AppColors.error,
                  l10n?.customerLocationLabel ?? 'موقع العميل'),
              if (hasProvider)
                _buildLegendItem(
                    AppColors.success, l10n?.yourLocationLabel ?? 'موقعك'),
            ],
          ),
          if (distance != null && hasProvider) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.straighten_rounded, size: 16, color: AppColors.orangePrimary),
                const SizedBox(width: 6),
                Text(
                  l10n?.approxDistance(_formatDistance(distance)) ??
                      'المسافة التقريبية: ${_formatDistance(distance)}',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: hasProvider ? _openInMaps : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.orangePrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.navigation_rounded, size: 18, color: Colors.white),
                    label: Text(
                      l10n?.openRouteInMaps ?? 'فتح مسار في الخرائط',
                      style: const TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.orangePrimary,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: _isLocating ? null : _locateCurrentPosition,
                  tooltip: l10n?.locateCurrentPositionTooltip ??
                      'تحديد موقعي الحالي',
                  icon: _isLocating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.my_location_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
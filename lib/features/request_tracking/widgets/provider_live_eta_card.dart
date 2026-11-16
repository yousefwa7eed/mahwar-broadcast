import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/services/order_alarm_service.dart';
import '../../../core/utils/distance.dart';
import '../../../core/utils/distance_format.dart';
import '../../../core/utils/provider_silence.dart';
import '../../../core/utils/supabase_time.dart';
import '../../../core/widgets/tracking_state_line.dart';
import '../../../l10n/app_localizations.dart';

/// المسافة اللحظية بين العميل والمزوّد + وقت الوصول المتوقع.
///
/// المصدر جدول `order_provider_locations` الذي يكتبه المزوّد كل ~20 ثانية
/// أثناء الطلب المؤكَّد. الودجت يشترك في التحديثات الحيَّة بنفسه حتى يعمل في
/// بطاقة الرئيسية وشاشة التتبع معاً. سرعة المزوّد تُقدَّر من متتالية النقاط
/// (مع تمهيد EMA لتقليل اهتزاز GPS)، ووقت الوصول = المتبقي ÷ السرعة.
///
/// بلا صف بعد (قبل تطبيق الـmigration أو قبل أول تحديث من المزوّد) يُعرض
/// تحذير صمت فقط بعد 7 دقائق من التأكيد — قبله لا يُرسم شيء. وبعد آخر نقطة
/// بأكثر من 7 دقائق تتحوّل البطاقة لتحذير مع عدد الدقائق.
///
/// لا عدّاد إغلاق هنا: الخادم لم يعد يُغلق الطلب المؤكَّد تلقائياً.
class ProviderLiveEtaCard extends StatefulWidget {
  final String orderId;
  final double destinationLat;
  final double destinationLng;
  final Color accent;

  /// لحظة التأكيد (orders.updated_at للطلب المؤكَّد) — مرجع الصمت عندما لا
  /// تصل أي نقطة موقع أصلًا. بغيابه لا يُعرض تحذير «لا توجد إشارة».
  final DateTime? confirmedAt;

  /// إجراء الاتصال بالمزوّد — يُمرَّر من الشاشة الكبيرة وحدها.
  final VoidCallback? onCall;

  /// نسخة مصغّرة لبطاقة الرئيسية: سطر واحد بدل بطاقة كاملة.
  final bool compact;

  const ProviderLiveEtaCard({
    super.key,
    required this.orderId,
    required this.destinationLat,
    required this.destinationLng,
    this.accent = AppColors.orangePrimary,
    this.confirmedAt,
    this.onCall,
    this.compact = false,
  });

  @override
  State<ProviderLiveEtaCard> createState() => _ProviderLiveEtaCardState();
}

class _ProviderLiveEtaCardState extends State<ProviderLiveEtaCard> {
  static const double _minSpeedMps = 2.5; // ~9 كم/س — حد أدنى للزحام/الانتظار
  static const double _maxSpeedMps = 25.0; // ~90 كم/س — حد أقصى منطقي للطريق
  static const Duration _staleAfter = ProviderSilence.ownerWarning;

  final SupabaseClient? _client = _clientOrNull();

  /// اختبارات الودجت تبني البطاقة بلا Supabase مبدئي — وقتها لا نقرأ ولا
  /// نشترك، والودجت يبقى مخفياً بدل أن ينفجر.
  static SupabaseClient? _clientOrNull() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  double? _lat;
  double? _lng;
  DateTime? _updatedAt;

  /// النقطة السابقة لحساب السرعة بين تحديثين.
  double? _prevLat;
  double? _prevLng;
  DateTime? _prevAt;

  /// سرعة ممهّدة بالأمتار/ثانية (EMA) — تُصفَّر لو تباعدت العينات كثيراً.
  double? _speedMps;

  RealtimeChannel? _channel;
  Timer? _stalenessTimer;

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
    if (_client != null) {
      _stalenessTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        // إعادة البناء دورياً: لتحديث «منذ X دقيقة» ورسالة الصمت حتى قبل
        // وصول أول نقطة موقع.
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _stalenessTimer?.cancel();
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _load() async {
    final client = _client;
    if (client == null) return;
    try {
      final row = await client
          .from('order_provider_locations')
          .select('latitude, longitude, updated_at')
          .eq('order_id', widget.orderId)
          .maybeSingle();
      if (row == null || !mounted) {
        // لا نقطة أصلًا: المنبّه يُحسب من لحظة التأكيد — المزوّد الذي لم يبدأ
        // التحرك بعد التأكيد أسوأ حالة، لا أسلمها.
        final confirmedAt = widget.confirmedAt;
        if (row == null && confirmedAt != null) _armAlarm(confirmedAt);
        return;
      }
      _apply(
        (row['latitude'] as num).toDouble(),
        (row['longitude'] as num).toDouble(),
        parseSupabaseTimestamp(row['updated_at']),
      );
    } catch (_) {
      // الجدول غير موجود بعد أو صف غير مقروء — الودجت يبقى مخفياً.
    }
  }

  /// يسلّح منبّه الصمت المحلي على (وقت آخر نقطة + 7 دقائق). كل نقطة جديدة
  /// تُعيد الجدولة، فلا يرنّ إلا إذا انقطع المزوّد فعلًا — ولو كان التطبيق
  /// مغلقًا وقتها.
  void _armAlarm(DateTime signalAt) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    unawaited(
      OrderAlarmService.instance.arm(
        orderId: widget.orderId,
        signalAt: signalAt,
        title: l10n?.orderAlarmTitle ?? 'طلبك محتاج متابعة',
        body:
            l10n?.orderAlarmBody ??
            'مفيش تحديث لموقع المزوّد — افتح محور تشوف الوضع وتقرر تكمل أو تلغي.',
      ),
    );
  }

  void _subscribe() {
    final client = _client;
    if (client == null) return;
    _channel = client
        .channel(
          'order-provider-location-${widget.orderId}-'
          '${DateTime.now().microsecondsSinceEpoch}',
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_provider_locations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'order_id',
            value: widget.orderId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            final lat = record['latitude'];
            final lng = record['longitude'];
            if (lat is! num || lng is! num) return;
            _apply(
              lat.toDouble(),
              lng.toDouble(),
              parseSupabaseTimestamp(record['updated_at']),
            );
          },
        )
        .subscribe();
  }

  void _apply(double lat, double lng, DateTime? at) {
    final now = DateTime.now();
    final stamp = at ?? now;

    final prevLat = _prevLat;
    final prevLng = _prevLng;
    final prevAt = _prevAt;
    if (prevLat != null && prevLng != null && prevAt != null) {
      final seconds = stamp.difference(prevAt).inMilliseconds / 1000;
      // عينات متقاربة جداً (نفس النقطة أو ضجيج GPS) لا تقيس سرعة موثوقة.
      if (seconds >= 5 && seconds <= 180) {
        final sample = distanceMeters(prevLat, prevLng, lat, lng) / seconds;
        // حركة أقل من 0.5 م/ث تُعدّ ثباتاً: لا نُدخلها في المتوسط كي لا
        // يقفز وقت الوصول لمئات الدقائق أثناء انتظار إشارة مرور.
        if (sample >= 0.5) {
          final speed = _speedMps;
          _speedMps = speed == null ? sample : (speed * 0.6 + sample * 0.4);
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _prevLat = lat;
      _prevLng = lng;
      _prevAt = stamp;
      _lat = lat;
      _lng = lng;
      _updatedAt = stamp;
    });
    _armAlarm(stamp);
  }

  bool get _isStale {
    final updatedAt = _updatedAt;
    if (updatedAt == null) return false;
    return ProviderSilence.since(lastLocationAt: updatedAt) > _staleAfter;
  }

  /// لا توجد أي نقطة موقع أصلًا ومرّ وقت التحذير منذ التأكيد.
  bool get _isSilentSinceConfirmation =>
      _updatedAt == null &&
      ProviderSilence.since(confirmedAt: widget.confirmedAt) >= _staleAfter;

  double? get _distance {
    final lat = _lat;
    final lng = _lng;
    if (lat == null || lng == null) return null;
    return optionalDistanceMeters(
      widget.destinationLat,
      widget.destinationLng,
      lat,
      lng,
    );
  }

  int? get _etaMinutes {
    final distance = _distance;
    if (distance == null) return null;
    final speed = (_speedMps ?? _minSpeedMps).clamp(_minSpeedMps, _maxSpeedMps);
    return (distance / speed / 60).ceil().clamp(0, 240);
  }

  bool get _approaching {
    final distance = _distance;
    return distance != null && distance < 400;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);

    if (_lat == null || _lng == null) {
      if (_isSilentSinceConfirmation) {
        return _warningCard(isDark: isDark, l10n: l10n);
      }
      return const SizedBox.shrink();
    }
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (_isStale) return _warningCard(isDark: isDark, l10n: l10n);

    final distance = _distance;
    if (distance == null) return const SizedBox.shrink();
    final distanceText = formatApproxDistance(
      distance,
      meterUnit: l10n?.m ?? 'م',
      kmUnit: l10n?.km ?? 'كم',
    );

    if (widget.compact) {
      return _shell(
        isDark: isDark,
        child: Row(
          children: [
            Icon(Icons.near_me_rounded, size: 16, color: widget.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n?.providerLiveDistanceLabel ?? 'المزوّد على بُعد',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: secondary,
                ),
              ),
            ),
            Text(
              distanceText,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '· ${_etaLabel(l10n)}',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: widget.accent,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: widget.accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.near_me_rounded,
                  size: 20,
                  color: widget.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n?.providerLiveDistanceLabel ?? 'المزوّد على بُعد',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
            ],
          ),
          // حكم الخادم على اتجاه حركة المزوّد (على الطريق/واقف/مش بيقرب).
          TrackingStateLine(orderId: widget.orderId),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n?.providerLiveDistanceLabel ?? 'المزوّد على بُعد',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11.5,
                        color: secondary,
                      ),
                    ),
                    Text(
                      distanceText,
                      style: TextStyle(
                        fontFamily: 'Zain',
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n?.providerEtaLiveLabel ?? 'الوصول المتوقع',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11.5,
                      color: secondary,
                    ),
                  ),
                  Text(
                    _etaLabel(l10n),
                    style: TextStyle(
                      fontFamily: 'Zain',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: widget.accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (_approaching) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 15,
                  color: AppColors.success,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n?.providerEtaApproaching ?? 'المزوّد قريب جدًا منك',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.success,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// تحذير الصمت: لا نقطة موقع أصلًا، أو آخر نقطة قديمة. نسخة مصغّرة في
  /// كارت الرئيسية (سطر)، وكاملة في شاشة التتبع مع زر اتصال اختياري.
  Widget _warningCard({
    required bool isDark,
    required AppLocalizations? l10n,
  }) {
    final minutes = ProviderSilence.since(
      lastLocationAt: _updatedAt,
      confirmedAt: widget.confirmedAt,
    ).inMinutes;
    final message = _updatedAt == null
        ? (l10n?.providerEtaNoSignal ??
            'لم يصلنا أي تحديث لموقع المزوّد بعد التأكيد.')
        : (l10n?.providerEtaStaleSince(minutes) ??
            'تعذّر تحديث موقع المزوّد منذ $minutes دقيقة — قد يكون التطبيق مغلقًا عنده.');
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    if (widget.compact) {
      return _shell(
        isDark: isDark,
        child: Row(
          children: [
            const Icon(
              Icons.location_off_rounded,
              size: 16,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  height: 1.4,
                  color: secondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_off_rounded,
                size: 18,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.5,
                    color: secondary,
                  ),
                ),
              ),
            ],
          ),
          if (widget.onCall != null) ...[
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: widget.onCall,
                icon: const Icon(
                  Icons.call_rounded,
                  size: 16,
                  color: AppColors.orangePrimary,
                ),
                label: Text(
                  l10n?.providerStallCallAction ?? 'اتصل بالمزوّد',
                  style: const TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _etaLabel(AppLocalizations? l10n) {
    final minutes = _etaMinutes;
    if (minutes == null) return '—';
    return '~$minutes ${l10n?.min ?? 'دقيقة'}';
  }

  Widget _shell({required bool isDark, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

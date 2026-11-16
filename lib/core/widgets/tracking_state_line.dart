import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// سطر واحد يلخّص حكم الخادم على حركة المزوّد (`order_tracking_state`).
///
/// الحكم يُحسب في الدالة `refresh_order_tracking_states` كل دقيقة من مسار
/// نقاط الموقع الفعلي: هل يقترب من العميل؟ هل توقّف؟ هل يتحرك في اتجاهات
/// متضاربة؟ الودجت يعرض الحكم ولا يحسبه — فلا يعتمد على نقطتين متتاليتين على
/// جهاز العميل. يقرأ الصف مرة واحدة ثم يشترك في تحديثاته الحيّة.
///
/// نسختان: للعميل (عن المزوّد) وللمزوّد (عن نفسه). لا يُرسم شيء في الحالات
/// المحايدة (`unknown` / `moving`) أو حين لا يوجد صف بعد.
class TrackingStateLine extends StatefulWidget {
  final String orderId;
  final bool forProvider;

  const TrackingStateLine({
    super.key,
    required this.orderId,
    this.forProvider = false,
  });

  @override
  State<TrackingStateLine> createState() => _TrackingStateLineState();
}

class _TrackingStateLineState extends State<TrackingStateLine> {
  final SupabaseClient? _client = _clientOrNull();

  String? _state;
  int _stillFor = 0;

  /// اختبارات الودجت تبني بلا Supabase مبدئي — عندها يبقى السطر مخفيًا.
  static SupabaseClient? _clientOrNull() {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
    _subscribe();
  }

  RealtimeChannel? _channel;

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }

  Future<void> _load() async {
    final client = _client;
    if (client == null) return;
    try {
      final row = await client
          .from('order_tracking_state')
          .select('state, still_for_seconds')
          .eq('order_id', widget.orderId)
          .maybeSingle();
      if (row == null || !mounted) return;
      setState(() {
        _state = row['state'] as String?;
        _stillFor = (row['still_for_seconds'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // الجدول غير موجود بعد أو الصف غير مقروء — السطر يبقى مخفيًا.
    }
  }

  void _subscribe() {
    final client = _client;
    if (client == null) return;
    _channel = client
        .channel(
          'tracking-state-${widget.orderId}-${widget.forProvider ? 'p' : 'o'}-'
          '${DateTime.now().microsecondsSinceEpoch}',
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_tracking_state',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'order_id',
            value: widget.orderId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isEmpty || !mounted) return;
            setState(() {
              _state = record['state'] as String?;
              _stillFor = (record['still_for_seconds'] as num?)?.toInt() ?? 0;
            });
          },
        )
        .subscribe();
  }

  /// الدقائق التي مرّت بلا حركة — من الخادم، وبحد أدنى 1 حتى لا نعرض «0».
  int get _stillMinutes {
    final minutes = _stillFor ~/ 60;
    return minutes < 1 ? 1 : minutes;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final presentation = _presentation(l10n);
    if (presentation == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(presentation.icon, size: 15, color: presentation.color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              presentation.text,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: presentation.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _StatePresentation? _presentation(AppLocalizations? l10n) =>
      widget.forProvider ? _providerLine(l10n) : _ownerLine(l10n);

  _StatePresentation? _ownerLine(AppLocalizations? l10n) {
    switch (_state) {
      case 'arrived':
        return _StatePresentation(
          icon: Icons.flag_rounded,
          color: AppColors.success,
          text: l10n?.trackingStateArrived ?? 'المزوّد وصل مكانك — استعد للاستلام',
        );
      case 'approaching':
        return _StatePresentation(
          icon: Icons.near_me_rounded,
          color: AppColors.success,
          text: l10n?.trackingStateApproaching ?? 'المزوّد في طريقه إليك',
        );
      case 'stationary':
        return _StatePresentation(
          icon: Icons.local_parking_rounded,
          color: AppColors.warning,
          text:
              l10n?.trackingStateStationary(_stillMinutes) ??
              'المزوّد واقف من $_stillMinutes دقيقة',
        );
      case 'wandering':
        return _StatePresentation(
          icon: Icons.alt_route_rounded,
          color: AppColors.warning,
          text:
              l10n?.trackingStateWandering ??
              'المزوّد بيتحرك لكن مش بيقرب منك',
        );
      default:
        // silent: بطاقة المسافة الحية تعرض تحذير الصمت نفسها.
        // moving/unknown: لا حكم بعد.
        return null;
    }
  }

  _StatePresentation? _providerLine(AppLocalizations? l10n) {
    switch (_state) {
      case 'silent':
        return _StatePresentation(
          icon: Icons.location_off_rounded,
          color: AppColors.warning,
          text:
              l10n?.trackingStateProviderSilent ??
              'موقعك مش بيتبعت — افتح التطبيق وفعّل الموقع',
        );
      case 'stationary':
        return _StatePresentation(
          icon: Icons.local_parking_rounded,
          color: AppColors.warning,
          text:
              l10n?.trackingStateProviderStationary(_stillMinutes) ??
              'موقعك مش بيتحرك من $_stillMinutes دقيقة — حرّك العربية',
        );
      case 'wandering':
        return _StatePresentation(
          icon: Icons.alt_route_rounded,
          color: AppColors.warning,
          text:
              l10n?.trackingStateProviderWandering ??
              'تحركك مش بيقرّبك من العميل — راجع الاتجاه',
        );
      case 'approaching':
      case 'moving':
        return _StatePresentation(
          icon: Icons.near_me_rounded,
          color: AppColors.success,
          text: l10n?.trackingStateProviderApproaching ?? 'في طريقك للعميل',
        );
      default:
        return null;
    }
  }
}

class _StatePresentation {
  final IconData icon;
  final Color color;
  final String text;

  const _StatePresentation({
    required this.icon,
    required this.color,
    required this.text,
  });
}

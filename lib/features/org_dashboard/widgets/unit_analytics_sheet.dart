import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../l10n/app_localizations.dart';
import '../org_dashboard_data.dart';

/// ورقة «أداء الوحدة» — أرقام شهر واحد لكل وحدة من `get_unit_monthly_stats`:
/// العروض والقبول/الرفض/الانتهاء عليها، والطلبات المكتملة وإيرادها.
/// الشهر الافتراضي هو شهر القاهرة الحالي، ويمكن الرجوع لشهور سابقة.
Future<void> showUnitAnalyticsSheet(
  BuildContext context, {
  required OrgUnit unit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _UnitAnalyticsSheet(unit: unit),
  );
}

class _UnitAnalyticsSheet extends StatefulWidget {
  final OrgUnit unit;

  const _UnitAnalyticsSheet({required this.unit});

  @override
  State<_UnitAnalyticsSheet> createState() => _UnitAnalyticsSheetState();
}

class _UnitAnalyticsSheetState extends State<_UnitAnalyticsSheet> {
  final SupabaseClient _client = Supabase.instance.client;

  UnitMonthStatsBundle? _bundle;
  String? _month;
  String? _latestMonth;
  bool _loading = true;
  bool _failed = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final raw = await _client.rpc(
        'get_unit_monthly_stats',
        params: {'p_month': ?_month},
      );
      if (!mounted) return;
      final bundle = raw is Map<String, dynamic>
          ? UnitMonthStatsBundle.fromJson(raw)
          : const UnitMonthStatsBundle(month: '', units: []);
      setState(() {
        _bundle = bundle;
        _month = bundle.month.isEmpty ? _month : bundle.month;
        _latestMonth ??= _month;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      debugPrint('[UnitAnalytics] load failed: $e');
      setState(() {
        _loading = false;
        _failed = true;
        _errorText = RpcErrorTranslator.translate(
          e,
          AppLocalizations.of(context),
        );
      });
    }
  }

  DateTime? _monthDate(String? month) {
    if (month == null || month.length < 7) return null;
    final year = int.tryParse(month.substring(0, 4));
    final m = int.tryParse(month.substring(5, 7));
    if (year == null || m == null) return null;
    return DateTime(year, m);
  }

  void _shiftMonth(int delta) {
    final current = _monthDate(_month);
    if (current == null || _loading) return;
    final next = DateTime(current.year, current.month + delta);
    final nextKey =
        '${next.year}-${next.month.toString().padLeft(2, '0')}';
    if (delta > 0 && _latestMonth != null && nextKey.compareTo(_latestMonth!) > 0) {
      return;
    }
    _month = nextKey;
    _load();
  }

  bool get _canGoNext =>
      _month != null && _latestMonth != null && _month!.compareTo(_latestMonth!) < 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final egp = l10n?.egp ?? 'ج.م';

    final label = (widget.unit.label ?? '').trim().isNotEmpty
        ? widget.unit.label!.trim()
        : (l10n?.orgUnitVacant ?? 'وحدة شاغرة');
    final date = _monthDate(_month);
    final monthLabel = date == null
        ? '—'
        : MaterialLocalizations.of(context).formatMonthYear(date);
    final stats = _bundle?.forUnit(widget.unit.id);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n?.orgUnitAnalyticsTitle(label) ??
                  'أداء $label',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            if ((widget.unit.driverName ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                widget.unit.driverName!,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: secondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  tooltip: l10n?.orgUnitAnalyticsPrevMonth ?? 'الشهر السابق',
                  icon: Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_right_rounded
                        : Icons.chevron_left_rounded,
                  ),
                  onPressed: _loading ? null : () => _shiftMonth(-1),
                ),
                Expanded(
                  child: Text(
                    monthLabel,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n?.orgUnitAnalyticsNextMonth ?? 'الشهر التالي',
                  icon: Icon(
                    Directionality.of(context) == TextDirection.rtl
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  onPressed: _loading || !_canGoNext
                      ? null
                      : () => _shiftMonth(1),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_failed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(
                      _errorText ??
                          l10n?.orgUnitAnalyticsLoadError ??
                          'تعذّر تحميل إحصاءات الوحدة. حاول تاني.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _load,
                      child: Text(
                        l10n?.retry ?? 'إعادة المحاولة',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (stats == null ||
                (stats.offersTotal == 0 &&
                    stats.ordersCompleted == 0 &&
                    stats.ordersCancelled == 0))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Text(
                  l10n?.orgUnitAnalyticsEmpty ??
                      'مفيش حركة على الوحدة دي في الشهر ده.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    height: 1.5,
                    color: secondary,
                  ),
                ),
              )
            else
              _statsBody(
                stats: stats,
                egp: egp,
                primary: primary,
                secondary: secondary,
                isDark: isDark,
                l10n: l10n,
              ),
          ],
        ),
      ),
    );
  }

  Widget _statsBody({
    required UnitMonthlyStats stats,
    required String egp,
    required Color primary,
    required Color secondary,
    required bool isDark,
    required AppLocalizations? l10n,
  }) {
    final rows = <Widget>[
      _row(
        label: l10n?.orgUnitAnalyticsOffers ?? 'العروض اللي وصلتها',
        value: '${stats.offersTotal}',
        primary: primary,
        secondary: secondary,
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          '${l10n?.orgUnitAnalyticsAuto ?? 'تلقائي'} ${stats.offersAuto} · '
          '${l10n?.orgUnitAnalyticsManual ?? 'يدوي'} ${stats.offersManual}',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11.5,
            color: secondary,
          ),
        ),
      ),
      _row(
        label: l10n?.orgUnitAnalyticsAccepted ?? 'قبلها',
        value: '${stats.offersAccepted}',
        primary: primary,
        secondary: secondary,
      ),
      _row(
        label: l10n?.orgUnitAnalyticsRejected ?? 'رفضها',
        value: '${stats.offersRejected}',
        primary: primary,
        secondary: secondary,
      ),
      _row(
        label: l10n?.orgUnitAnalyticsExpired ?? 'انتهت من غير رد',
        value: '${stats.offersExpired}',
        primary: primary,
        secondary: secondary,
      ),
      if (stats.acceptanceRate != null)
        _row(
          label: l10n?.orgUnitAnalyticsAcceptance ?? 'نسبة القبول',
          value: '${(stats.acceptanceRate! * 100).round()}%',
          primary: primary,
          secondary: secondary,
        ),
      const SizedBox(height: 6),
      _row(
        label: l10n?.orgUnitAnalyticsCompleted ?? 'طلبات خلّصها',
        value: '${stats.ordersCompleted}',
        primary: primary,
        secondary: secondary,
      ),
      _row(
        label: l10n?.orgUnitAnalyticsRevenue ?? 'الإيراد',
        value: '${stats.revenue.toStringAsFixed(0)} $egp',
        primary: primary,
        secondary: secondary,
      ),
      if (stats.ordersCancelled > 0)
        _row(
          label: l10n?.orgUnitAnalyticsCancelled ?? 'طلبات اتلغت',
          value: '${stats.ordersCancelled}',
          primary: primary,
          secondary: secondary,
        ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }

  Widget _row({
    required String label,
    required String value,
    required Color primary,
    required Color secondary,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: secondary,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
        ],
      ),
    );
  }
}

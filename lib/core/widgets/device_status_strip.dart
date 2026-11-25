import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// شريط حالة الجهاز داخل التطبيق للمنظور اللوحي: الساعة ونوع الاتصال
/// (واي فاي/بيانات) ومستوى البطارية فوق أزرار التنقل الجانبية، برمادي خفيف
/// وأيقونات كل نظام (آيفون/أندرويد) بدل شريط النظام الموجود على الهواتف.
class DeviceStatusStrip extends StatefulWidget {
  const DeviceStatusStrip({super.key, required this.isDark});

  final bool isDark;

  @override
  State<DeviceStatusStrip> createState() => _DeviceStatusStripState();
}

enum _ConnectionKind { none, wifi, cellular }

class _DeviceStatusStripState extends State<DeviceStatusStrip> {
  final Battery _battery = Battery();
  final Connectivity _connectivity = Connectivity();

  DateTime _now = DateTime.now();
  _ConnectionKind _connection = _ConnectionKind.wifi;
  int? _batteryLevel;
  bool _charging = false;

  Timer? _clockTimer;
  Timer? _batteryPoll;
  StreamSubscription<BatteryState>? _batterySub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    _scheduleClockTick();
    _readBattery();
    _batteryPoll = Timer.periodic(
      const Duration(minutes: 3),
      (_) => _readBattery(),
    );
    _batterySub = _battery.onBatteryStateChanged.listen(
      (state) => _applyChargingState(state),
      onError: (_) {},
    );
    _readConnection();
    _connectivitySub = _connectivity.onConnectivityChanged.listen(
      _applyConnection,
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _batteryPoll?.cancel();
    _batterySub?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }

  /// نبضة واحدة عند رأس كل دقيقة بدل مؤقّت كل ثانية، فلا تتحرك الساعة إلا
  /// حين يتغيّر المعروض فعلًا.
  void _scheduleClockTick() {
    _clockTimer?.cancel();
    final now = DateTime.now();
    final nextMinute = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    ).add(const Duration(minutes: 1));
    _clockTimer = Timer(nextMinute.difference(now), () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _scheduleClockTick();
    });
  }

  Future<void> _readBattery() async {
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      if (!mounted) return;
      setState(() {
        _batteryLevel = level;
        _charging =
            state == BatteryState.charging || state == BatteryState.full;
      });
    } catch (_) {
      // جهاز بلا بطارية (محاكي/سطح مكتب) — يبقى المخزَّن كما هو.
    }
  }

  void _applyChargingState(BatteryState state) {
    if (!mounted) return;
    final charging = state == BatteryState.charging || state == BatteryState.full;
    if (charging != _charging) setState(() => _charging = charging);
  }

  Future<void> _readConnection() async {
    try {
      _applyConnection(await _connectivity.checkConnectivity());
    } catch (_) {
      // تعذّر الفحص — يبقى آخر تصنيف معروضًا.
    }
  }

  void _applyConnection(List<ConnectivityResult> results) {
    if (!mounted) return;
    final _ConnectionKind kind;
    if (results.isEmpty ||
        results.every((result) => result == ConnectivityResult.none)) {
      kind = _ConnectionKind.none;
    } else if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      kind = _ConnectionKind.wifi;
    } else {
      kind = _ConnectionKind.cellular;
    }
    if (kind != _connection) setState(() => _connection = kind);
  }

  @override
  Widget build(BuildContext context) {
    final isCupertino = defaultTargetPlatform == TargetPlatform.iOS;
    final color = widget.isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );

    return Padding(
      padding: EdgeInsets.only(
        top: MediaQuery.paddingOf(context).top + 12,
        bottom: 4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            time,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              height: 1.1,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _connectionIcon(isCupertino),
                size: isCupertino ? 14 : 13,
                color: color,
              ),
              const SizedBox(width: 6),
              Icon(
                _batteryIcon(isCupertino),
                size: isCupertino ? 18 : 17,
                color: color,
              ),
            ],
          ),
        ],
      ),
    );
  }

  IconData _connectionIcon(bool isCupertino) {
    switch (_connection) {
      case _ConnectionKind.wifi:
        return isCupertino ? CupertinoIcons.wifi : Icons.wifi_rounded;
      case _ConnectionKind.cellular:
        return isCupertino
            ? CupertinoIcons.antenna_radiowaves_left_right
            : Icons.signal_cellular_alt_rounded;
      case _ConnectionKind.none:
        return isCupertino ? CupertinoIcons.wifi_slash : Icons.wifi_off_rounded;
    }
  }

  IconData _batteryIcon(bool isCupertino) {
    final level = _batteryLevel;
    if (isCupertino) {
      if (_charging) return CupertinoIcons.battery_charging;
      if (level == null) return CupertinoIcons.battery_25;
      if (level <= 12) return CupertinoIcons.battery_0;
      if (level <= 45) return CupertinoIcons.battery_25;
      if (level <= 88) return CupertinoIcons.battery_75_percent;
      return CupertinoIcons.battery_100;
    }
    if (_charging) return Icons.battery_charging_full_rounded;
    if (level == null) return Icons.battery_5_bar_rounded;
    if (level >= 95) return Icons.battery_full_rounded;
    const bars = [
      Icons.battery_0_bar_rounded,
      Icons.battery_1_bar_rounded,
      Icons.battery_2_bar_rounded,
      Icons.battery_3_bar_rounded,
      Icons.battery_4_bar_rounded,
      Icons.battery_5_bar_rounded,
      Icons.battery_6_bar_rounded,
    ];
    final index = (level.clamp(0, 100) * 7 ~/ 100).clamp(0, 6);
    return bars[index];
  }
}

import 'package:flutter/widgets.dart';

import '../services/client_telemetry.dart';

/// يقيس زمن بناء الشاشة بعد كل تنقّل: من لحظة دفع المسار حتى أول إطارين
/// (الإطار الأول يبدأ الانتقال، والثاني يثبت محتوى الشاشة). الشاشات البطيئة
/// فقط تُبلَّغ — التنقّل الطبيعي لا يُرسل شيئًا.
///
/// منفصل عن `ScreenTimeService` (الذي يقيس مدة البقاء، لا زمن الفتح).
class TelemetryRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name == null || name.isEmpty) return;
    final stopwatch = Stopwatch()..start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ClientTelemetry.instance.recordPage(name, stopwatch.elapsedMilliseconds);
      });
    });
  }
}
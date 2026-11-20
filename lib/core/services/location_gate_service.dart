import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

/// حالة بوابة الموقع على مستوى التطبيق.
enum LocationGateStatus {
  /// لم يُفحص بعد (بداية التشغيل أو فشل الفحص) — لا نحجب على المجهول.
  unknown,
  allowed,
  serviceOff,
  permissionDenied,
  permissionDeniedForever,
}

/// بوابة الموقع العامة: محور يحتاج موقع العميل والمزوّد لربطهما ببعض ومتابعة
/// الوصول، فيُمنع استخدام التطبيق بعد تسجيل الدخول حتى تُفعَّل خدمة الموقع
/// ويُمنح الإذن.
///
/// الفحص هنا **لا يطلب** الإذن — يقرأ الحالة فقط (طلب الإذن يحدث من شاشة
/// البوابة نفسها حين يضغط المستخدم «السماح بالموقع») حتى لا يظهر برومبت
/// النظام من سياق غامض.
///
/// الفحص مجدول كل 20 ثانية وفي المقدمة فقط؛ فشل قراءة المنصة يفتح البوابة
/// (fail-open) لأن الخادم يبقى خط الدفاع لمنع إكمال الطلب بلا موقع.
class LocationGateService with WidgetsBindingObserver {
  LocationGateService._();

  static final LocationGateService instance = LocationGateService._();

  static const Duration _pollInterval = Duration(seconds: 20);

  LocationGateStatus _status = LocationGateStatus.unknown;
  Timer? _timer;
  bool _started = false;
  bool _checking = false;

  LocationGateStatus get status => _status;

  /// تثبيت الحالة يدويًا في الاختبارات بدل قراءة المنصة.
  @visibleForTesting
  void debugSetStatus(LocationGateStatus status) => _status = status;

  /// هل يجب منع الاستخدام الآن؟ جهل الحالة أو فشل الفحص لا يحجب.
  bool get isBlocked =>
      _status == LocationGateStatus.serviceOff ||
      _status == LocationGateStatus.permissionDenied ||
      _status == LocationGateStatus.permissionDeniedForever;

  Future<LocationGateStatus> refresh() async {
    if (_checking) return _status;
    _checking = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _status = LocationGateStatus.serviceOff;
        return _status;
      }
      final permission = await Geolocator.checkPermission();
      _status = switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationGateStatus.allowed,
        LocationPermission.deniedForever =>
          LocationGateStatus.permissionDeniedForever,
        LocationPermission.denied || LocationPermission.unableToDetermine =>
          LocationGateStatus.permissionDenied,
      };
      return _status;
    } catch (_) {
      _status = LocationGateStatus.unknown;
      return _status;
    } finally {
      _checking = false;
    }
  }

  /// يُستدعى مرة واحدة من `main()` — لا من الاختبارات.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_pollInterval, (_) {
      unawaited(refresh());
    });
    unawaited(refresh());
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _timer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }
}

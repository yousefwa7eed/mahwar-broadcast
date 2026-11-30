import 'dart:async';
import 'dart:ui' show Locale;

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

final Geocoding _geocoding = Geocoding();

/// جزء عنوان صالح للعرض: لازم يحتوي حرفاً واحداً على الأقل. يمنع ظهور
/// الإحداثيات أو الأكواد الفنية (مثل رموز Plus Code) كعنوان للمستخدم.
final RegExp _hasLetters = RegExp(r'[A-Za-z\u0600-\u06FF]');

/// رمز Plus Code مثل MX4V+8Q — يحتوي حروفاً لكنه ليس اسماً يفهمه المستخدم.
final RegExp _plusCode = RegExp(
  r'^[A-Za-z0-9]{2,8}\+[A-Za-z0-9]{1,8}$',
  caseSensitive: false,
);

/// نتيجة تحديد موقع مُحسّن (refinePosition): إحداثيات + دقة + علم تقريبي.
class RefinedFix {
  const RefinedFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.isApproximate,
  });

  /// خط العرض.
  final double latitude;

  /// خط الطول.
  final double longitude;

  /// دقة التحديد بالأمتار (position.accuracy).
  final double accuracyMeters;

  /// true إذا كانت الدقة أكبر من الهدف المطلوب (افتراضياً 50 م).
  /// في هذه الحالة الموقع «تقريبي» ويُنصح المستخدم بتحسينه.
  final bool isApproximate;
}

/// يجيب الموقع الحالي للجهاز ويحوّله إلى عنوان نصي (عكس الجيوكودينغ)،
/// ويزوّد النتيجة مؤقتاً حتى لا تتكرر استدعاءات GPS مع كل شاشة.
class LocationService {
  LocationService._();

  static final LocationService instance = LocationService._();

  Position? _lastPosition;
  String? _lastAddress;

  /// آخر موقع عرفه التطبيق محليًا بلا أي طلب GPS — لبدء الخرائط عليه فورًا
  /// ثم تحديثه عند وصول تحديد جديد. null يعني «لم يُحدَّد بعد».
  Position? get cachedPosition => _lastPosition;

  /// مهلة تحديد موقع مباشر قبل اعتباره فشلاً (ثوانٍ).
  static const Duration _fixTimeout = Duration(seconds: 10);

  /// تحديد "مُسبَق" في الخلفية: عند استدعاء [prewarmRefinedPosition] يُبدأ تحديد
  /// دقيقاً (refinePosition) وتُخزّن المستقبلية. لاحقاً يمكن لـ
  /// [takePrewarmedRefinedPosition] استلامها فوراً إن اكتملت، أو null إن لم
  /// تكن مُبدأة — فيبدأ المُستدعي تحديداً جديداً.
  Future<RefinedFix?>? _refineWarmUp;

  /// يبدأ تحديداً دقيقاً في الخلفية (يُستدعى عند فتح شاشة الطلب) حتى يكون
  /// التحديد جاهزاً بسرعة عند الضغط على «موقعي». لا يفعل شيئاً إن كان جارياً.
  void prewarmRefinedPosition() {
    _refineWarmUp ??= refinePosition();
  }

  /// يُسلّم نتيجة التحديد المُسبَق (إن وُجد) ويصفّرها؛ يعيد null إن لم يكن هناك
  /// تحديد مُسبَق جارٍ. يتيح للمُنتقي طلب تحديد جديد إن كان القديم غير متاح.
  Future<RefinedFix?> takePrewarmedRefinedPosition() {
    final pending = _refineWarmUp;
    _refineWarmUp = null;
    return pending ?? Future<RefinedFix?>.value();
  }

  /// تحديد أدق: يستمع لتيّار المواقع ويعيد أول تحديد بدقة ≤ [targetAccuracyMeters]
  /// فوراً، وإلا يحتفظ بأفضل تحديد حتى انتهاء [maxDuration] ثم يعيده.
  ///
  /// يعيد null فقط لو: الخدمة مغلقة، الصلاحية مرفوضة، أو خطأ في التيّار.
  ///
  /// معلمات التبعية (للاختبارات الوحدوية):
  /// - [positionStreamFactory] دالة تعيد التيّار (افتراضي: high accuracy stream).
  /// - [isServiceEnabled] دالة تتحقق من تفعيل GPS (افتراضي: Geolocator.isLocationServiceEnabled).
  /// - [checkPermission] دالة تفحص الصلاحية (افتراضي: Geolocator.checkPermission).
  /// - [requestPermission] دالة تطلب الصلاحية (افتراضي: Geolocator.requestPermission).
  Future<RefinedFix?> refinePosition({
    double targetAccuracyMeters = 50,
    Duration maxDuration = const Duration(seconds: 20),
    Stream<Position> Function()? positionStreamFactory,
    Future<bool> Function()? isServiceEnabled,
    Future<LocationPermission> Function()? checkPermission,
    Future<LocationPermission> Function()? requestPermission,
  }) async {
    final serviceCheck =
        isServiceEnabled ?? Geolocator.isLocationServiceEnabled;
    final check = checkPermission ?? Geolocator.checkPermission;
    final request = requestPermission ?? Geolocator.requestPermission;

    if (!await serviceCheck()) return null;
    var permission = await check();
    if (permission == LocationPermission.denied) {
      permission = await request();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final factory =
        positionStreamFactory ??
        () => Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        );

    RefinedFix? best;
    final completer = Completer<RefinedFix?>();
    StreamSubscription<Position>? sub;
    Timer? timeoutTimer;

    void finish() {
      if (completer.isCompleted) return;
      timeoutTimer?.cancel();
      sub?.cancel();
      completer.complete(best);
    }

    try {
      sub = factory().listen(
        (position) {
          final fix = RefinedFix(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracyMeters: position.accuracy,
            isApproximate: position.accuracy > targetAccuracyMeters,
          );
          if (best == null || fix.accuracyMeters < best!.accuracyMeters) {
            best = fix;
          }
          if (fix.accuracyMeters <= targetAccuracyMeters) {
            finish();
          }
        },
        onError: (_) {
          finish();
        },
        cancelOnError: true,
      );
      timeoutTimer = Timer(maxDuration, finish);
    } catch (_) {
      return best;
    }

    return completer.future;
  }

  /// تيّار تحديث دوري للموقع كل [every] — للشاشات التي تعرض موقع المستخدم
  /// متجددًا أثناء بقائها مفتوحة. لا تصدر نقطتين متزامنتين: نبضة تُفوَّت إن
  /// كان التحديد السابق لم ينتهِ. توقّف المؤقّت بإلغاء الاشتراك.
  ///
  /// حماية من التدهور: نبضة بدقة أسوأ بوضوح من آخر نقطة مرسلة تُتجاهَل، حتى
  /// لا يستبدل تحديدُ الشبكة/الأبراج تحديداً أدقَّ فيقفز الدبوس بعيداً.
  Stream<Position> watch({Duration every = const Duration(seconds: 5)}) {
    late final StreamController<Position> controller;
    Timer? timer;
    var busy = false;
    double? lastAccuracy;

    Future<void> tick() async {
      if (busy || controller.isClosed) return;
      busy = true;
      try {
        final position = await getCurrentPosition(forceRefresh: true);
        if (position != null && !controller.isClosed) {
          final previous = lastAccuracy;
          final clearlyWorse =
              previous != null &&
              isClearlyWorseAccuracy(previous, position.accuracy);
          if (!clearlyWorse) {
            lastAccuracy = position.accuracy;
            controller.add(position);
          }
        }
      } catch (_) {
        // نبضة فاشلة لا توقف التيّار؛ النبضة التالية تحاول مجددًا.
      } finally {
        busy = false;
      }
    }

    controller = StreamController<Position>(
      onListen: () {
        tick();
        timer = Timer.periodic(every, (_) => tick());
      },
      onCancel: () {
        timer?.cancel();
        timer = null;
      },
    );
    return controller.stream;
  }

  /// يعيد ضبط القيم المخزّنة مؤقتاً (يُستخدم لو تغيّر الموقع بشكل جوهري).
  void resetCache() {
    _lastPosition = null;
    _lastAddress = null;
  }

  /// يجيب الموقع الحالي بعد التأكد من تفعيل الخدمة وطلب الصلاحية.
  /// يعيد null فقط لو الخدمة مغلقة أو الصلاحية مرفوضة أو فشل التحديد كله.
  ///
  /// بقيمة forceRefresh = true: نطلب تحديداً مباشراً جديداً بالدقة العالية
  /// أولاً (الملاذ الأول)، ثم بالدقة المتوسطة، ولا نُسقط إلى آخر موقع معروف
  /// من الجهاز إلا كملاذ أخير. بقيمة false: نُفضل مخزون الذاكرة ثم آخر موقع
  /// معروف (سريع) ثم GPS مباشر.
  ///
  /// [maxLastKnownAge] (اختياري): عند ضبطه يقتصر قبول آخر موقع معروف على ما
  /// كان زمنه ضمن هذه المدة (خلاف ذلك يُعامَل كعديم). الافتراضي null يُبقي
  /// السلوك الحالي كما هو لجميع المتصلين.
  ///
  /// تُعرض دقة الإحداثيات (position.accuracy بالأمتار) على المتصل ليقرر
  /// عليها — لا تُتجاهل.
  Future<Position?> getCurrentPosition({
    bool forceRefresh = false,
    Duration? maxLastKnownAge,
  }) async {
    if (!forceRefresh && _lastPosition != null) return _lastPosition;

    // فحص الخدمة والصلاحية قد يرمي إذا فشلت قناة المنصة (مثلاً بعد إعادة
    // تشغيل حارة الـ engine)؛ نلتقطه ونحاول تحديداً مباشراً بدل التعليق.
    LocationPermission permission;
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
    } catch (_) {
      return _tryDirectFix(LocationAccuracy.high);
    }

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }

    if (!forceRefresh && _lastPosition != null) return _lastPosition;

    if (forceRefresh) {
      // تحديد مباشر جديد يجب ألا يُستبدل بموقع قديم أثناء وجوده.
      Position? fresh = await _tryDirectFix(LocationAccuracy.high);
      fresh ??= await _tryDirectFix(LocationAccuracy.medium);
      if (fresh != null) {
        _lastPosition = fresh;
        return fresh;
      }
      // ملاذ أخير فقط: آخر موقع يعرفه الجهاز، بنقاوته الأصلية (accuracy)،
      // وضمن العمر الأقصى إن طُلبت قيود الحداثة (maxLastKnownAge).
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null &&
            isFreshEnough(lastKnown.timestamp, maxLastKnownAge)) {
          _lastPosition = lastKnown;
          return lastKnown;
        }
        return null;
      } catch (_) {
        return null;
      }
    }

    // المسار السريع (بدون قوة): آخر موقع معروف ثم GPS مباشر.
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null &&
          isFreshEnough(lastKnown.timestamp, maxLastKnownAge)) {
        _lastPosition = lastKnown;
        return lastKnown;
      }
    } catch (_) {
      // نكمل لمحاولة GPS المباشر
    }

    return _tryDirectFix(LocationAccuracy.high);
  }

  /// تحديد سريع للرسم الأول على الخريطة: من ذاكرة التطبيق، ثم آخر موقع
  /// معروف حديث على الجهاز، ثم تحديد منخفض الدقة (شبكة/أبراج — أسرع من GPS
  /// البارد). الغرض ظهور الدبوس خلال ثوانٍ ثم تحسينه بـ [refinePosition]؛
  /// لا يُستخدم كتحديد نهائي بلا شارة دقة.
  Future<Position?> getFastPosition({
    Duration maxLastKnownAge = const Duration(minutes: 5),
    Duration timeLimit = const Duration(seconds: 6),
  }) async {
    if (_lastPosition != null &&
        isFreshEnough(_lastPosition!.timestamp, maxLastKnownAge)) {
      return _lastPosition;
    }
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null &&
          isFreshEnough(lastKnown.timestamp, maxLastKnownAge)) {
        _lastPosition = lastKnown;
        return lastKnown;
      }
    } catch (_) {
      // نكمل بالتحديد منخفض الدقة
    }
    final quick = await _tryDirectFix(
      LocationAccuracy.low,
      timeLimit: timeLimit,
    );
    if (quick != null) _lastPosition = quick;
    return quick;
  }

  /// هل منح المستخدم صلاحية «الموقع الدقيق» بدل «التقريبي» (أندرويد 12+)؟
  /// true = دقيق، false = تقريبي فقط (التحديد سيبقى بعيداً بكيلومترات مهما
  /// انتظرنا)، null = تعذّر الفحص أو المنصة لا تميّز.
  Future<bool?> isPreciseLocationGranted() async {
    try {
      final status = await Geolocator.getLocationAccuracy();
      if (status == LocationAccuracyStatus.precise) return true;
      if (status == LocationAccuracyStatus.reduced) return false;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// محاولة تحديد مباشر واحد بدقة معيّنة وبمهلة زمنية محدودة.
  /// يعيد null عند أي فشل أو تجاوز المهلة (لا يعلق لأجل غير مسمى).
  Future<Position?> _tryDirectFix(
    LocationAccuracy accuracy, {
    Duration timeLimit = _fixTimeout,
  }) async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: accuracy,
          timeLimit: timeLimit,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  /// قاعدة كشف التدهور في [watch]: هل الدقة الجديدة ([next] بالأمتار) أسوأ
  /// بوضوح من السابقة ([previous]) — أكبر بـ50% وأكثر من 20 متراً في آنٍ
  /// واحد — فلا تستحق استبدال نقطة أدق على الخريطة؟ مفصولة لتُختبر وحدها.
  static bool isClearlyWorseAccuracy(double previous, double next) =>
      next > previous * 1.5 && next > previous + 20;

  /// دالة حداثة نقيّة: هل زمان [timestamp] ضمن [maxAge] بالنسبة إلى [now]؟
  /// عند غياب [maxAge] تُقبل أي قيمة (السلوك الحالي)، وعند غياب الطابع الزمني
  /// تُرفض. مفصولة عن الاستدعاء لتُختبَر وحدةً مستقلة.
  static bool isFreshEnough(
    DateTime? timestamp,
    Duration? maxAge, {
    DateTime? now,
  }) {
    if (maxAge == null) return true;
    if (timestamp == null) return false;
    final reference = now ?? DateTime.now();
    return reference.difference(timestamp).abs() <= maxAge;
  }

  /// يبني عنواناً مقروءاً من أجزاء [Placemark]: يتجاهل الأجزاء الفارغة أو
  /// التي بلا حروف (أرقام/رموز)، يزيل التكرار، ويقصّر على [maxParts] جزءاً
  /// حتى يبقى العنوان سطراً مفهوماً لا سجلاً فنياً.
  static String composeAddress(List<String?> parts, {int maxParts = 3}) {
    final out = <String>[];
    for (final raw in parts) {
      final part = (raw ?? '').trim();
      if (part.isEmpty || !_hasLetters.hasMatch(part)) continue;
      // أكواد Plus Code تحتوي حروفاً لكنها رموز لا أسماء.
      if (_plusCode.hasMatch(part)) continue;
      if (out.any((p) => p.toLowerCase() == part.toLowerCase())) continue;
      out.add(part);
      if (out.length >= maxParts) break;
    }
    return out.join('، ');
  }

  /// يحوّل Placemark إلى عنوان بأسماء يفهمها المستخدم — بلا إحداثيات ولا أكواد.
  static String _addressFromPlacemark(Placemark p) {
    return composeAddress([
      p.street,
      p.subLocality,
      p.subAdministrativeArea,
      p.locality,
      p.administrativeArea,
      p.country,
    ]);
  }

  /// يجيب عنواناً نصياً مقروءاً للموقع الحالي (مثل: المعادي، القاهرة، مصر).
  /// يعيد null لو الموقع غير متاح أو رفض المستخدم الصلاحية **أو تعذّر الحصول
  /// على أسماء** — لا نعرض إحداثيات خام للمستخدم أبداً.
  /// [position] تحديد جاهز من المتصل (استُدعي getCurrentPosition عنده) —
  /// يمنع طلب GPS ثانٍ لنفس الشاشة.
  /// [localeId] لغة أسماء الأماكن المطلوبة من الجيوكودينغ (مثل 'ar').
  Future<String?> getCurrentAddress({
    bool forceRefresh = false,
    Position? position,
    String? localeId,
  }) async {
    if (!forceRefresh && _lastAddress != null && _lastAddress!.isNotEmpty) {
      return _lastAddress;
    }

    final fix =
        position ?? await getCurrentPosition(forceRefresh: forceRefresh);
    if (fix == null) return null;

    String address = '';
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        fix.latitude,
        fix.longitude,
        locale: localeId != null ? Locale(localeId) : null,
      );
      if (placemarks.isNotEmpty) {
        address = _addressFromPlacemark(placemarks.first);
      }
    } catch (_) {
      // نكمل بقيمة فارغة — المتصل يعرض اسماً بديلاً مفهوماً.
    }

    if (address.isEmpty) return null;

    _lastAddress = address;
    return address;
  }

  /// يحوّل إحداثيات معيّنة إلى عنوان نصي مقروء (مثل: المعادي، القاهرة، مصر).
  /// يعيد نصاً فارغاً إن فشل التحويل أو لم يوجد عنوان بأسماء — بلا إحداثيات.
  Future<String> getAddressForLocation(
    double latitude,
    double longitude, {
    String? localeId,
  }) async {
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        latitude,
        longitude,
        locale: localeId != null ? Locale(localeId) : null,
      );
      if (placemarks.isNotEmpty) {
        return _addressFromPlacemark(placemarks.first);
      }
    } catch (_) {
      // نكمل بالنص الفارغ
    }
    return '';
  }
}

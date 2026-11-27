import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_version.dart';

/// أحداث التجربة إلى جدول `client_events` عبر `log_client_events`.
///
/// Crashlytics يرى الانهيار، لكنه لا يرى ما يشعر به المستخدم: طلب استغرق
/// 12 ثانية، 500 من الخادم، أو جلسة انتهت فجأة بلا ضغط على «تسجيل الخروج».
/// هنا نلتقط ذلك كله من ثلاث نقاط واحدة:
///   · [TelemetryHttpClient] — كل طلب Supabase (RPC / REST / Auth / Functions)
///     يُقاس زمنه وحالته، فالشبكة كلها مراقبة بلا لمس أي استدعاء.
///   · `AuthCubit` — يفرّق بين خروج طلبه المستخدم وخروج وقع من تحته.
///   · مراقب التنقّل — زمن بناء الشاشة الجديدة (تعثّر الواجهة لا الشبكة).
///
/// الحدود المقصودة:
///   · الأحداث المتشابهة تُجمَّع محليًا في `occurrences` قبل أي إرسال،
///     فلا يذهب صف لكل تكرار.
///   · لا نصوص حرة ولا هواتف ولا رسائل خطأ خام: الاسم بنية تقنية
///     (`rpc/<name>/<status>`, `page/<route>`, `error/<Type>`) والتفاصيل أرقام
///     وحالات فقط.
///   · كل شيء محاط بـ try/catch: المراقبة لا تُسقط التطبيق أبدًا، وإذا فشل
///     الإرسال تُحتفظ الدفعة للتكتكة التالية (سقف 60 توقيعًا).
class ClientTelemetry with WidgetsBindingObserver {
  ClientTelemetry._();

  static final ClientTelemetry instance = ClientTelemetry._();

  /// أقل من هذا لا يزعج المالك: طلبات عادية لا تُسجَّل.
  static const int slowRequestMs = 4000;
  static const int slowPageMs = 2500;

  bool _started = false;
  bool _flushing = false;
  bool _sentUnexpectedSignOut = false;
  int? _lastRefreshStatus;
  Timer? _timer;

  final Map<String, _PendingEvent> _pending = <String, _PendingEvent>{};

  /// يُستبدل في الاختبارات لتفادي Supabase الحقيقي.
  @visibleForTesting
  Future<void> Function(Map<String, dynamic> payload)? senderOverride;

  bool get isStarted => _started;

  /// يُستدعى مرة واحدة من `main()` بعد تهيئة Supabase.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    _chainFlutterErrorHandler();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      unawaited(flush());
    });
  }

  /// يُلحق المراقبة بمهندس الأخطاء القائم (Crashlytics في الإصدار) بدل أن
  /// يزيله: الاثنان يتلقيان كل خطأ إطار. النوع المستقل يمنع الإلحاق المزدوج.
  void _chainFlutterErrorHandler() {
    final previous = FlutterError.onError;
    if (previous is ChainedErrorHandler) return;
    FlutterError.onError = ChainedErrorHandler(previous, (details) {
      recordError(
        details.exception.runtimeType.toString(),
        at: details.stack == null ? null : _firstFrame(details.stack!),
      );
    }).call;
  }

  static String _firstFrame(StackTrace stack) {
    final line = stack.toString().split('\n').first;
    return line.length > 90 ? line.substring(0, 90) : line;
  }

  // ---------------------------------------------------------------------------
  // الشبكة: يُركَّب كـ httpClient في Supabase.initialize
  // ---------------------------------------------------------------------------

  void onHttpResponse({
    required http.BaseRequest request,
    required int statusCode,
    required int elapsedMs,
    String? query,
  }) {
    if (!_started) return;
    try {
      final path = _requestPath(request, query);
      if (path == null) return;

      if (path == 'auth/v1/token' && query == 'refresh_token') {
        _lastRefreshStatus = statusCode;
      }

      if (statusCode >= 500) {
        _add(kind: 'request', name: '$path/$statusCode', severity: 'error', httpStatus: statusCode);
      } else if (statusCode == 408 || statusCode == 429) {
        _add(kind: 'request', name: '$path/$statusCode', severity: 'warn', httpStatus: statusCode);
      } else if (statusCode == 401) {
        _add(kind: 'request', name: '$path/401', severity: 'warn', httpStatus: statusCode);
      } else if (elapsedMs >= slowRequestMs && _isTimedSurface(path)) {
        _add(
          kind: 'request',
          name: '$path/slow',
          severity: elapsedMs >= slowRequestMs * 3 ? 'error' : 'warn',
          durationMs: elapsedMs,
        );
      }
    } catch (_) {
      // المراقبة لا تُسقط طلبًا أبدًا.
    }
  }

  void onHttpFailure(http.BaseRequest request, int elapsedMs, String? query) {
    if (!_started) return;
    try {
      final path = _requestPath(request, query);
      if (path == null) return;
      _add(kind: 'request', name: '$path/network', severity: 'error', durationMs: elapsedMs);
    } catch (_) {}
  }

  /// مسار تقني قصير بلا استعلامات ولا معرّفات:
  /// `rest/v1/rpc/<fn>` · `rest/v1/<table>` · `auth/v1/<op>` · `functions/v1/<fn>`
  String? _requestPath(http.BaseRequest request, String? query) {
    final segments = request.url.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    if (segments.length >= 4 && segments[0] == 'rest' && segments[1] == 'v1' && segments[2] == 'rpc') {
      return 'rpc/${segments[3]}';
    }
    if (segments.length >= 3 && segments[0] == 'rest' && segments[1] == 'v1') {
      return 'db/${segments[2]}';
    }
    if (segments.length >= 4 && segments[0] == 'functions' && segments[1] == 'v1') {
      return 'fn/${segments[2]}';
    }
    if (segments[0] == 'storage') return null;
    // auth/v1/<op> وأي مسار آخر: أول ثلاثة مقاطع بلا معرّفات.
    return segments.take(3).join('/');
  }

  /// الصور والرفع الطويل طبيعي؛ البطء غير الطبيعي يهم فقط في القراءة/الكتابة.
  bool _isTimedSurface(String path) =>
      path.startsWith('rpc/') || path.startsWith('db/') || path.startsWith('fn/');

  // ---------------------------------------------------------------------------
  // الواجهة والمصادقة
  // ---------------------------------------------------------------------------

  void recordPage(String route, int elapsedMs) {
    if (!_started) return;
    if (elapsedMs < slowPageMs) return;
    try {
      _add(kind: 'page', name: 'page/$route', severity: 'warn', durationMs: elapsedMs);
    } catch (_) {}
  }

  void recordError(String type, {String? at}) {
    if (!_started) return;
    try {
      _add(
        kind: 'error',
        name: 'error/${type.isEmpty ? 'unknown' : type}',
        severity: 'error',
        detail: at == null ? null : {'at': at},
      );
    } catch (_) {}
  }

  /// خروج طلبه المستخدم أو فرضه الخادم (حظر/عزل جهاز) — ليس عطلًا.
  void noteExpectedSignOut(String cause) {
    if (!_started) return;
    _sentUnexpectedSignOut = false;
    if (cause == 'revoked') {
      _add(kind: 'auth', name: 'auth/signout-revoked', severity: 'info');
    }
  }

  /// خرج المستخدم بلا طلب منه: انتهت الجلسة أو رفض تجديدها. أكثر شكوى تحتاج
  /// تشخيصًا فوريًا، وفيها آخر حالة لتجديد التوكن حتى نعرف من رفضها.
  void noteUnexpectedSignOut() {
    if (!_started) return;
    if (_sentUnexpectedSignOut) return;
    _sentUnexpectedSignOut = true;
    final status = _lastRefreshStatus;
    _add(
      kind: 'auth',
      name: 'auth/signout-unexpected',
      severity: 'error',
      detail: status == null ? null : {'last_refresh_status': status},
    );
    unawaited(flush());
  }

  // ---------------------------------------------------------------------------
  // التجميع والإرسال
  // ---------------------------------------------------------------------------

  void _add({
    required String kind,
    required String name,
    required String severity,
    int? durationMs,
    int? httpStatus,
    Map<String, dynamic>? detail,
  }) {
    final cleanName = name.length > 120 ? name.substring(0, 120) : name;
    final key = '$kind|$cleanName';
    final existing = _pending[key];
    if (existing != null) {
      if (existing.occurrences < 1000) existing.occurrences++;
      if (durationMs != null && durationMs > (existing.durationMs ?? 0)) {
        existing.durationMs = durationMs;
      }
      if (severity == 'error') existing.severity = 'error';
      return;
    }
    if (_pending.length >= 60) {
      // لا نتراكم بلا سقف: نرسل ما لدينا ونبدأ من جديد.
      unawaited(flush());
      if (_pending.length >= 60) return;
    }
    _pending[key] = _PendingEvent(
      kind: kind,
      name: cleanName,
      severity: severity,
      durationMs: durationMs,
      httpStatus: httpStatus,
      detail: detail,
    );
  }

  Future<void> flush() async {
    if (!_started || _flushing || _pending.isEmpty) return;
    _flushing = true;
    final batch = _pending.values
        .map((e) => e.toPayload())
        .toList(growable: false);
    _pending.clear();
    try {
      await _send({
        'p_events': batch,
        'p_app_version': AppVersion.instance.text,
        'p_platform': _platformName(),
        'p_mode': kReleaseMode
            ? 'release'
            : (kProfileMode ? 'profile' : 'debug'),
      });
    } catch (_) {
      // فشل الإرسال (شبكة/إقلاع مبكر): نعيد الدفعة للحفاظ عليها للتكتكة القادمة.
      for (final event in batch) {
        final key = '${event['kind']}|${event['name']}';
        final restored = _PendingEvent.fromPayload(event);
        final existing = _pending[key];
        if (existing == null) {
          _pending[key] = restored;
        } else {
          final merged = existing.occurrences + restored.occurrences;
          existing.occurrences = merged > 1000 ? 1000 : merged;
        }
      }
      if (_pending.length > 200) {
        _pending.clear(); // سقف الذاكرة أهم من دفعة قديمة.
      }
    } finally {
      _flushing = false;
    }
  }

  Future<void> _send(Map<String, dynamic> payload) async {
    final override = senderOverride;
    if (override != null) {
      await override(payload);
      return;
    }
    final client = Supabase.instance.client;
    if (client.auth.currentUser == null) {
      // قبل الدخول لا هوية للأحداث: نعيدها للحين لعلها تُرسل بعد التسجيل.
      throw StateError('not authenticated');
    }
    await client.rpc('log_client_events', params: payload).timeout(
      const Duration(seconds: 12),
    );
  }

  static String _platformName() {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return 'other';
    }
  }

  /// إرسال عند مغادرة التطبيق: الدفعة تُحفظ قبل أن يعلّق النظام العملية.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      unawaited(flush());
    }
  }

  @visibleForTesting
  void stopForTesting() {
    _started = false;
    _timer?.cancel();
    _timer = null;
    _pending.clear();
    WidgetsBinding.instance.removeObserver(this);
  }
}

/// مهندس أخطاء متسلسل: ينادي المعالج السابق (Crashlytics/presentError) ثم
/// يمرّر الخطأ للمراقبة. الكائن القابل للنداء يمنع إعادة الالتفاف عند إقلاع
/// ثانٍ في الاختبارات (نفحص نوعه قبل الإلحاق).
@visibleForTesting
class ChainedErrorHandler {
  ChainedErrorHandler(this.previous, this.onError);

  final void Function(FlutterErrorDetails details)? previous;
  final void Function(FlutterErrorDetails details) onError;

  void call(FlutterErrorDetails details) {
    previous?.call(details);
    onError(details);
  }
}

class _PendingEvent {
  _PendingEvent({
    required this.kind,
    required this.name,
    required this.severity,
    this.durationMs,
    this.httpStatus,
    this.detail,
    this.occurrences = 1,
  });

  final String kind;
  final String name;
  String severity;
  int? durationMs;
  final int? httpStatus;
  final Map<String, dynamic>? detail;
  int occurrences;

  Map<String, dynamic> toPayload() => {
    'kind': kind,
    'name': name,
    'severity': severity,
    'occurrences': occurrences,
    if (durationMs != null) 'duration_ms': durationMs,
    if (httpStatus != null) 'http_status': httpStatus,
    if (detail != null) 'detail': detail,
  };

  static _PendingEvent fromPayload(Map<String, dynamic> payload) => _PendingEvent(
    kind: payload['kind'] as String,
    name: payload['name'] as String,
    severity: payload['severity'] as String,
    durationMs: payload['duration_ms'] as int?,
    httpStatus: payload['http_status'] as int?,
    detail: payload['detail'] as Map<String, dynamic>?,
    occurrences: (payload['occurrences'] as int?) ?? 1,
  );
}

/// عميل HTTP يغلف كل طلبات Supabase بقياس زمن وحالة بلا تغيير في أي استدعاء.
class TelemetryHttpClient extends http.BaseClient {
  TelemetryHttpClient({http.Client? inner}) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final stopwatch = Stopwatch()..start();
    try {
      final response = await _inner.send(request);
      ClientTelemetry.instance.onHttpResponse(
        request: request,
        statusCode: response.statusCode,
        elapsedMs: stopwatch.elapsedMilliseconds,
        query: request.url.queryParameters['grant_type'],
      );
      return response;
    } catch (error) {
      ClientTelemetry.instance.onHttpFailure(
        request,
        stopwatch.elapsedMilliseconds,
        request.url.queryParameters['grant_type'],
      );
      rethrow;
    }
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}

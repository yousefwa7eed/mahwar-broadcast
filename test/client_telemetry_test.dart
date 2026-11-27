import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mahwar/core/services/client_telemetry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final telemetry = ClientTelemetry.instance;
  void Function(FlutterErrorDetails)? originalHandler;
  List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];

  setUp(() {
    originalHandler = FlutterError.onError;
    sent = <Map<String, dynamic>>[];
    telemetry.senderOverride = (payload) async {
      sent.add(payload);
    };
    telemetry.start();
  });

  tearDown(() {
    telemetry.stopForTesting();
    telemetry.senderOverride = null;
    FlutterError.onError = originalHandler;
  });

  http.Request request(String url) => http.Request('GET', Uri.parse(url));

  group('تحديد الأحداث', () {
    test('الطلب البطيء فقط فوق 4 ثوانٍ يُسجَّل', () async {
      telemetry.onHttpResponse(
        request: request('https://x.supabase.co/rest/v1/rpc/provider_heartbeat'),
        statusCode: 200,
        elapsedMs: 1200,
      );
      await telemetry.flush();
      expect(sent, isEmpty);

      telemetry.onHttpResponse(
        request: request('https://x.supabase.co/rest/v1/rpc/provider_heartbeat'),
        statusCode: 200,
        elapsedMs: 5200,
      );
      await telemetry.flush();
      expect(sent.single['p_events'], hasLength(1));
      final event = (sent.single['p_events'] as List).single as Map;
      expect(event['name'], 'rpc/provider_heartbeat/slow');
      expect(event['severity'], 'warn');
      expect(event['duration_ms'], 5200);
    });

    test('فشل الخادم يُسجَّل كخطأ مع حالته', () async {
      telemetry.onHttpResponse(
        request: request('https://x.supabase.co/rest/v1/rpc/create_order_for_provider'),
        statusCode: 503,
        elapsedMs: 300,
      );
      await telemetry.flush();
      final event = ((sent.single['p_events'] as List).single) as Map;
      expect(event['name'], 'rpc/create_order_for_provider/503');
      expect(event['severity'], 'error');
      expect(event['http_status'], 503);
    });

    test('الصور لا تُعدّ بطيئة مهما طال الرفع', () async {
      telemetry.onHttpResponse(
        request: request(
          'https://x.supabase.co/storage/v1/object/support-attachments/support/u/x.jpg',
        ),
        statusCode: 200,
        elapsedMs: 9000,
      );
      await telemetry.flush();
      expect(sent, isEmpty);
    });

    test('التكرار يُجمَّع في حدث واحد بعدّاد', () async {
      for (var i = 0; i < 3; i++) {
        telemetry.onHttpResponse(
          request: request('https://x.supabase.co/rest/v1/rpc/get_nearest_providers'),
          statusCode: 500,
          elapsedMs: 200,
        );
      }
      await telemetry.flush();
      final event = ((sent.single['p_events'] as List).single) as Map;
      expect(sent.single['p_events'], hasLength(1));
      expect(event['occurrences'], 3);
    });

    test('الشاشة تُسجَّل فقط لو تجاوزت الحد', () async {
      telemetry.recordPage('request-tracking', 1200);
      await telemetry.flush();
      expect(sent, isEmpty);

      telemetry.recordPage('request-tracking', 4100);
      await telemetry.flush();
      final event = ((sent.single['p_events'] as List).single) as Map;
      expect(event['name'], 'page/request-tracking');
      expect(event['kind'], 'page');
    });

    test('خروج غير متوقع يحمل آخر حالة تجديد للتوكن', () async {
      telemetry.onHttpResponse(
        request: request(
          'https://x.supabase.co/auth/v1/token?grant_type=refresh_token',
        ),
        statusCode: 400,
        elapsedMs: 150,
        query: 'refresh_token',
      );
      telemetry.noteUnexpectedSignOut();
      // الحدث الحرج يُرسل فورًا من داخل noteUnexpectedSignOut.
      await pumpEventQueue();

      final event = ((sent.single['p_events'] as List).single) as Map;
      expect(event['name'], 'auth/signout-unexpected');
      expect(event['severity'], 'error');
      expect((event['detail'] as Map)['last_refresh_status'], 400);
    });

    test('الخروج المتوقع لا يُسجَّل كخطأ', () async {
      telemetry.noteExpectedSignOut('user');
      await telemetry.flush();
      expect(sent, isEmpty);

      telemetry.noteExpectedSignOut('revoked');
      await telemetry.flush();
      final event = ((sent.single['p_events'] as List).single) as Map;
      expect(event['name'], 'auth/signout-revoked');
      expect(event['severity'], 'info');
    });
  });

  test('لا شيء يُرسل قبل تفعيل المراقبة', () async {
    telemetry.stopForTesting();
    telemetry.onHttpResponse(
      request: request('https://x.supabase.co/rest/v1/rpc/x'),
      statusCode: 500,
      elapsedMs: 10,
    );
    await telemetry.flush();
    expect(sent, isEmpty);
  });
}
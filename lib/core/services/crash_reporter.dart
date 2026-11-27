import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// تقارير الأعطال إلى Firebase Crashlytics.
///
/// التطبيق كان أعمى تمامًا عن أعطال الإنتاج: أي استثناء في Dart يُطبع في
/// الكونسول ويضيع. هنا نربط المصدرين الوحيدين اللذين يمرّا منه كل خطأ غير
/// معالَج: [FlutterError.onError] لأخطاء البناء/التخطيط/الرسم، و
/// [PlatformDispatcher.instance.onError] للاستثناءات غير المتزامنة
/// (بما فيها أخطاء zone الجذرية)، فنكتشف الانهيارات من الأجهزة نفسها.
///
/// يبقى معطّلًا في وضع التصحيح (لا نلوّث بيانات الإنتاج بأخطاء التطوير)،
/// ومحاطًا بـ try/catch لأن iOS لا يملك GoogleService-Info.plist بعد —
/// غياب Crashlytics لا يجوز أن يمنع التطبيق من الإقلاع.
class CrashReporter {
  const CrashReporter._();

  static bool _active = false;

  /// يُستدعى مرة واحدة من main() بعد Firebase.initializeApp().
  static Future<void> start() async {
    if (kDebugMode) return;

    final FirebaseCrashlytics crashlytics;
    try {
      crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(true);
    } catch (_) {
      return;
    }

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      unawaited(
        crashlytics
            .recordFlutterFatalError(details)
            .catchError((Object _) {}),
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(
        crashlytics
            .recordError(error, stack, fatal: true)
            .catchError((Object _) {}),
      );
      // true = الخطأ عولج هنا، فلا يُسقط العملية ولا يكرّره الـ zone.
      return true;
    };

    _active = true;
  }

  /// هل التسجيل مفعّل؟ (يستخدمه الاختبار ورسائل الإقلاع).
  static bool get isActive => _active;

  /// خطأ غير قاتل يُسجَّل مع سياقه (مثلاً فشل تحميل إعداد بعيد) بدل تجاهله.
  static void recordNonFatal(
    Object error,
    StackTrace stack, {
    String? reason,
  }) {
    if (!_active) return;
    unawaited(
      FirebaseCrashlytics.instance
          .recordError(error, stack, reason: reason, fatal: false)
          .catchError((Object _) {}),
    );
  }
}

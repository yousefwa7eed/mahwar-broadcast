import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  /// عنوان مشروع Supabase والمفتاح العام (anon). مصدر واحد يُستخدم في
  /// `Supabase.initialize` وفي بناء عميل معزول مؤقت للتحقق من كلمة المرور
  /// الحالية بلا المسّ بالجلسة الرئيسية. يمكن تجاوزهما عبر --dart-define.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://trgesfzojaoirutkkfcs.supabase.co',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRyZ2VzZnpvamFvaXJ1dGtrZmNzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYwNTIwMTMsImV4cCI6MjEwMTYyODAxM30.FtFVE8KilYJqU9hATPT1ylrVTjkmVx6UbQMIb_QvcXI',
  );

  /// الموقع العام لمحور — الشروط والسياسة والمعايير بنصّها الكامل. تُفتح
  /// صفحاته داخل المتصفح المضمّن من شاشات التطبيق (LinkOpener).
  static const String siteBaseUrl = 'https://mahwar.app';

  /// صفحة الاشتراكات على موقع محور — مصدر واحد في التطبيق كله (بطاقة العضوية
  /// في إعدادات المزوّد). تشرح مجانية فترة التأسيس، ومجانية النجدة والسحب
  /// للأبد، والعضوية الاختيارية التي ستأتي للظهور والترشيح والأولوية.
  static const String subscriptionsUrl = '$siteBaseUrl/subscriptions';

  /// تجاوز خطوة التحقق من رقم الهاتف (كود OTP) في وضع التطوير فقط.
  ///
  /// - [kDebugMode] يضمن أن التجاوز مستحيل في إصدارات Release: في البناء
  ///   الإنتاجي تُعوَّض قيمة kDebugMode بـ false وتُصبح جملة `&&` كلها false
  ///   بغض النظر عن قيمة OTP_DBG_BYPASS.
  /// - `OTP_DBG_BYPASS` هي flag إضافية تُفعَّل يدويًا في تشغيل التطوير
  ///   (المحاكي / اختبارات الـ integration):
  ///   `flutter run --dart-define=OTP_DBG_BYPASS=true`
  static const bool otpBypass = kDebugMode && bool.fromEnvironment('OTP_DBG_BYPASS');

  /// رقم حساب مراجع Google Play: رقم وهمي لا يستقبل SMS، فلو فُرضت عليه
  /// بوابة النسخة أو أرسل له رمز دخول لتعذّر عليه الدخول نهائيًا. يُستثنى في
  /// العميل فقط؛ الحارس الخادمي (`phone_confirmed_at` عبر
  /// `get_my_phone_verified`) يبقى هو الفيصل.
  static const String reviewDemoPhone = '01000000001';
}
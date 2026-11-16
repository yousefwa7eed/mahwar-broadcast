import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// إقرار قواعد الاستخدام محليًا لكل حساب على هذا الجهاز.
///
/// لا يوجد تغيير على الخادم: الإقرار يُخزَّن في SharedPreferences بخريطة
/// `userId → نسخة النص`. رفع [currentVersion] يعيد السؤال للجميع عند تغيير
/// جوهري في النصوص.
class TermsAcceptanceStore {
  TermsAcceptanceStore._();

  static final TermsAcceptanceStore instance = TermsAcceptanceStore._();

  static const String _key = 'terms_accepted_v1';

  /// مفتاح التخزين — مكشوف للاختبارات التي تحتاج تهيئة إقرار مسبق.
  static const String storageKey = _key;

  /// نسخة النصوص التي يُسجَّل الإقرار عليها.
  static const int currentVersion = 1;

  Future<bool> hasAccepted(String userId) async {
    final accepted = await _read();
    return (accepted[userId] ?? 0) >= currentVersion;
  }

  Future<void> accept(String userId) async {
    final accepted = await _read();
    accepted[userId] = currentVersion;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(accepted));
  }

  Future<Map<String, int>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, int>{};
      return <String, int>{
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is int)
            entry.key as String: entry.value as int,
      };
    } catch (_) {
      return <String, int>{};
    }
  }
}

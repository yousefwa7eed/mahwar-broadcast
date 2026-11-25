import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// خطوات الإعداد الأولي للمزوّد (ساعات العمل + مراجعة البيانات) محلية لكل
/// حساب على هذا الجهاز — لا يوجد علم على الخادم.
///
/// **غياب المفتاح = مكتمل**: كل مزوّد موجود قبل هذه الميزة لا يُعاد توجيهه.
/// نكتب `pending` فقط عند تسجيل مزوّد جديد، ثم `done` بعد التأكيد.
class ProviderOnboardingStore {
  ProviderOnboardingStore._();

  static final ProviderOnboardingStore instance = ProviderOnboardingStore._();

  static const String _key = 'provider_onboarding_v1';

  /// مفتاح التخزين — مكشوف للاختبارات التي تحتاج تهيئة حالة مسبقة.
  static const String storageKey = _key;

  static const String _pending = 'pending';
  static const String _done = 'done';

  Future<bool> isPending(String userId) async {
    final states = await _read();
    return states[userId] == _pending;
  }

  Future<void> markPending(String userId) => _write(userId, _pending);

  Future<void> markDone(String userId) => _write(userId, _done);

  Future<void> _write(String userId, String state) async {
    final states = await _read();
    states[userId] = state;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(states));
  }

  Future<Map<String, String>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return <String, String>{
        for (final entry in decoded.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      };
    } catch (_) {
      return <String, String>{};
    }
  }
}

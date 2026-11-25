import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// سرّ الجهاز الذي يُربط به الطلب بمنشئه.
///
/// يُرسل كهيدر `x-device-key` مع كل طلب إلى Supabase، ويحفظه الخادم مجزّأً
/// (SHA-256) على صف الطلب. أي جهاز آخر يسجّل نفس الحساب لا يستطيع لاحقاً
/// إلغاء/تعديل طلب أُنشئ من هنا (يرفض الخادم بكود ORDER_OTHER_DEVICE)، ولا
/// يُقبل منه تحديث موقع بدل صاحب الطلب.
///
/// القيمة سرّ عشوائي ٣٢ بايت يُخزَّن في التخزين الآمن، لا يُعرض في أي واجهة
/// ولا يُسجَّل في أي سجل.
class DeviceKey {
  DeviceKey._();

  static final DeviceKey instance = DeviceKey._();

  static const headerName = 'x-device-key';
  static const _storage = FlutterSecureStorage();
  static const _storageKey = 'mahwar_device_key';

  String? _cached;

  /// القيمة الحالية (null قبل [load]) — تُقرأ متزامنة عند بناء رؤوس العميل.
  String? get value => _cached;

  /// يحمّل المفتاح من التخزين الآمن أو يولّد واحداً ويحفظه.
  ///
  /// لا يرمي أبداً: لو تعذّر الوصول للتخزين الآمن يبقى المفتاح في الذاكرة
  /// لهذه الجلسة — الطلبات تُربط بجهاز التطبيق الحالي، وهو أفضل من تعطّل
  /// الإقلاع، والطلبات القديمة تبقى محمية بلا رجعة.
  Future<String> load() async {
    final cached = _cached;
    if (cached != null) return cached;

    String? stored;
    try {
      stored = await _storage.read(key: _storageKey);
    } catch (_) {}

    if (stored == null || stored.length < 32) {
      stored = _generate();
      try {
        await _storage.write(key: _storageKey, value: stored);
      } catch (_) {}
    }

    _cached = stored;
    return stored;
  }

  static String _generate() {
    final rng = Random.secure();
    return List.generate(
      32,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }
}

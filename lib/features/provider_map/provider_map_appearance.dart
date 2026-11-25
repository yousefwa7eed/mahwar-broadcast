import 'package:shared_preferences/shared_preferences.dart';

/// درجة بروز علامة المزوّد على الخريطة.
///
/// العرض محلي بالكامل: القيمة تُحفظ على الجهاز فقط ولا تُرسل للخادم، ولا
/// تغيّر شكل العلامة عند أي عميل — تخصيص ظهور المزوّد للعملاء ميزة باقة
/// لاحقًا. حاليًا تُستخدم لمعاينة شكل العلامة داخل شاشة إعدادات الخريطة.
enum MapPinProminence {
  calm('calm'),
  balanced('balanced'),
  bold('bold');

  const MapPinProminence(this.storageValue);

  final String storageValue;

  /// أي قيمة غائبة أو غير معروفة ترجع للشكل المتوازن الافتراضي.
  static MapPinProminence parse(String? raw) {
    for (final value in values) {
      if (value.storageValue == raw) return value;
    }
    return MapPinProminence.balanced;
  }

  /// سمك الإطار الملوّن حول قرص الصورة.
  double get ringWidth => switch (this) {
    MapPinProminence.calm => 2.0,
    MapPinProminence.balanced => 2.5,
    MapPinProminence.bold => 3.5,
  };

  /// هالة ناعمة بلون مجال الخدمة (صفر = بلا هالة).
  double get glowAlpha => switch (this) {
    MapPinProminence.calm => 0.0,
    MapPinProminence.balanced => 0.0,
    MapPinProminence.bold => 0.16,
  };

  double get shadowAlpha => switch (this) {
    MapPinProminence.calm => 0.14,
    MapPinProminence.balanced => 0.20,
    MapPinProminence.bold => 0.30,
  };

  double get shadowBlur => switch (this) {
    MapPinProminence.calm => 6,
    MapPinProminence.balanced => 10,
    MapPinProminence.bold => 16,
  };
}

/// تخزين اختيار بروز العلامة محليًا — مفتاح منفصل عن أي إعداد يقرأه العميل.
class ProviderMapAppearanceStore {
  static const String _key = 'provider_map_pin_prominence_v1';

  static Future<MapPinProminence> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return MapPinProminence.parse(prefs.getString(_key));
    } catch (_) {
      return MapPinProminence.balanced;
    }
  }

  static Future<void> write(MapPinProminence value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.storageValue);
    } catch (_) {
      // فشل التخزين لا يمنع الاستخدام — الإعداد يعود للافتراضي في الجلسة
      // التالية فقط.
    }
  }
}

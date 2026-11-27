import 'package:shared_preferences/shared_preferences.dart';

/// علامة «شاهد المقدمة» لكل تثبيت — تُكتب مرة واحدة بعد أول تشغيل.
///
/// عامة بلا مفتاح مستخدم: المقدمة تشرح التطبيق قبل اختيار نوع الحساب.
/// حذف التطبيق يمحو العلامة، فتعود المقدمة للتثبيت الجديد — وهو المطلوب.
class OnboardingSeenStore {
  OnboardingSeenStore._();

  static final OnboardingSeenStore instance = OnboardingSeenStore._();

  static const String storageKey = 'onboarding_seen_v1';

  Future<bool> hasSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(storageKey) ?? false;
  }

  Future<void> markSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(storageKey, true);
  }
}

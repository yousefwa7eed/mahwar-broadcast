import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_settings_state.dart';

class AppSettingsCubit extends Cubit<AppSettingsState> {
  /// مفتاح اللغة المخزّنة — عام لأن إشعار الخدمة الأمامية يُبنى خارج شجرة
  /// الواجهة (بلا BuildContext) فيقرأ اللغة من هنا.
  static const localeStorageKey = 'app_locale';
  static const _themeKey = 'app_theme_mode';

  AppSettingsCubit()
      : super(
          const AppSettingsState(
            locale: Locale('ar'),
            themeMode: ThemeMode.light,
          ),
        ) {
    _loadPersistedSettings();
  }

  Future<void> _loadPersistedSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final storedLocale = prefs.getString(localeStorageKey);
    final themeName = prefs.getString(_themeKey) ?? 'light';

    // الإعدادات المخزّنة تُطبَّق فورًا وقبل أي طلب شبكة. سابقًا كان انتظار
    // profiles.language يسبق هذا التطبيق، وعند الإقلاع بلا إنترنت يطول
    // انتظار الفشل ثوانٍ تبقى فيها الواجهة على العربية الافتراضية — فتظهر
    // مثلًا شاشة «لا يوجد اتصال» بالعربية ثم تنقلب للإنجليزية بعدها.
    emit(
      AppSettingsState(
        locale: Locale(storedLocale ?? 'ar'),
        themeMode: themeName == 'dark' ? ThemeMode.dark : ThemeMode.light,
      ),
    );

    await _syncProfileLanguage(storedLocale);
  }

  /// مزامنة profiles.language بعد الإقلاع، في الخلفية بلا حجب الواجهة.
  Future<void> _syncProfileLanguage(String? storedLocale) async {
    final baseline = storedLocale ?? 'ar';
    final profileLanguage = await _fetchProfileLanguage();
    if (isClosed || profileLanguage == null) return;
    // المستخدم بدّل اللغة أثناء انتظار الرد — اختياره أهم من الملف الشخصي.
    if (state.locale.languageCode != baseline) return;

    if (storedLocale == null) {
      // أول إقلاع على هذا الجهاز: نتبنّى اللغة المخزّنة في الملف الشخصي.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(localeStorageKey, profileLanguage);
      if (isClosed || state.locale.languageCode != baseline) return;
      emit(state.copyWith(locale: Locale(profileLanguage)));
    } else if (profileLanguage != storedLocale) {
      await _pushLanguage(storedLocale);
    }
  }

  Future<void> toggleLocale() async {
    final nextLocale = state.locale.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar');

    emit(state.copyWith(locale: nextLocale));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(localeStorageKey, nextLocale.languageCode);

    await _pushLanguage(nextLocale.languageCode);
  }

  /// يخزّن اللغة في profiles.language — المصدر الذي يقرأه بناء نص إشعارات الدفع
  /// لتحديد لغة المستقبِل. صامت تمامًا: محاولة ثم إعادة محاولة واحدة، ثم نستسلم
  /// بلا رمي استثناء (أوفلاين / بلا جلسة → لا يتعطّل تبديل اللغة محليًا).
  Future<void> _pushLanguage(String languageCode) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser?.id;
        if (userId == null) return;
        await client
            .from('profiles')
            .update({'language': languageCode}).eq('id', userId);
        return;
      } catch (_) {
        // إعادة محاولة واحدة فقط.
      }
    }
  }

  /// حقن مصدر لغة الملف الشخصي من الاختبارات (شبكة وهمية) — وإلا فالاستعلام
  /// الحقيقي على Supabase.
  @visibleForTesting
  static Future<String?> Function()? debugProfileLanguageSource;

  /// يقرأ profiles.language الحالية للجلسة، أو null إن تعذّر (بلا جلسة/أوفلاين).
  Future<String?> _fetchProfileLanguage() async {
    final override = debugProfileLanguageSource;
    if (override != null) return override();
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return null;
      final row = await client
          .from('profiles')
          .select('language')
          .eq('id', userId)
          .maybeSingle();
      final value = row?['language'] as String?;
      return (value == 'ar' || value == 'en') ? value : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> toggleTheme() async {
    final nextTheme = state.themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;

    emit(state.copyWith(themeMode: nextTheme));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _themeKey,
      nextTheme == ThemeMode.dark ? 'dark' : 'light',
    );
  }
}

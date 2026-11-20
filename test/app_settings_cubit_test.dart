import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/settings/app_settings_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => AppSettingsCubit.debugProfileLanguageSource = null);

  test('اللغة المخزّنة تُطبَّق بلا انتظار الشبكة', () async {
    SharedPreferences.setMockInitialValues({
      AppSettingsCubit.localeStorageKey: 'en',
    });
    // رد الملف الشخصي لا يصل أبدًا — يحاكي الإقلاع بلا إنترنت.
    final never = Completer<String?>();
    AppSettingsCubit.debugProfileLanguageSource = () => never.future;

    final cubit = AppSettingsCubit();
    await pumpEventQueue();

    expect(cubit.state.locale.languageCode, 'en');

    never.complete(null);
    await cubit.close();
  });

  test('لغة الملف الشخصي لا تلغي اختيار المستخدم أثناء الانتظار', () async {
    SharedPreferences.setMockInitialValues({
      AppSettingsCubit.localeStorageKey: 'ar',
    });
    final pending = Completer<String?>();
    AppSettingsCubit.debugProfileLanguageSource = () => pending.future;

    final cubit = AppSettingsCubit();
    await pumpEventQueue();
    expect(cubit.state.locale.languageCode, 'ar');

    await cubit.toggleLocale();
    expect(cubit.state.locale.languageCode, 'en');

    pending.complete('ar');
    await pumpEventQueue();

    expect(cubit.state.locale.languageCode, 'en');
    await cubit.close();
  });
}

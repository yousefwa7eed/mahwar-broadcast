import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/auth/provider_onboarding_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final store = ProviderOnboardingStore.instance;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('المزوّد الموجود بلا علامة لا يُعاد توجيهه', () async {
    expect(await store.isPending('provider-a'), isFalse);
  });

  test('تسجيل جديد يعلّمه pending، والتأكيد ينهيه', () async {
    await store.markPending('provider-a');
    expect(await store.isPending('provider-a'), isTrue);
    expect(await store.isPending('provider-b'), isFalse);

    await store.markDone('provider-a');
    expect(await store.isPending('provider-a'), isFalse);
  });

  test('دخول ثانٍ بعد الإتمام لا يعيد الإعداد', () async {
    await store.markPending('provider-a');
    await store.markDone('provider-a');

    expect(await store.isPending('provider-a'), isFalse);
  });

  test('قيم تالفة في التخزين لا ترمي استثناءً', () async {
    SharedPreferences.setMockInitialValues({
      'provider_onboarding_v1': 'not-json',
    });
    expect(await store.isPending('provider-a'), isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mahwar/core/auth/terms_acceptance_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final store = TermsAcceptanceStore.instance;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('حساب جديد لم يقرّ بعد', () async {
    expect(await store.hasAccepted('user-a'), isFalse);
  });

  test('بعد الإقرار يصبح مقبولًا لنفس الحساب فقط', () async {
    await store.accept('user-a');

    expect(await store.hasAccepted('user-a'), isTrue);
    expect(await store.hasAccepted('user-b'), isFalse);
  });

  test('قيم تالفة في التخزين لا ترمي استثناءً', () async {
    SharedPreferences.setMockInitialValues({'terms_accepted_v1': 'not-json'});
    expect(await store.hasAccepted('user-a'), isFalse);
  });
}

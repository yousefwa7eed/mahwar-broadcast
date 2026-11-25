import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mahwar/core/auth/auth_cubit.dart' hide AuthState;
import 'package:mahwar/core/auth/signup_identity_params.dart';

import 'fakes/fake_auth_service.dart';

void main() {
  group('signup identity params', () {
    test('buildNationalIdAvailabilityParams contains only p_national_id', () {
      final params = buildNationalIdAvailabilityParams(
        nationalId: '30001011234567',
      );

      expect(params.keys.toSet(), {'p_national_id'});
      expect(params['p_national_id'], '30001011234567');
    });

    test('buildSignupPhoneAvailabilityParams contains only p_phone', () {
      final params = buildSignupPhoneAvailabilityParams(phone: '01123456789');

      expect(params.keys.toSet(), {'p_phone'});
      expect(params['p_phone'], '01123456789');
    });
  });

  group('AuthCubit signup identity checks', () {
    test('isNationalIdAvailable يمرّر الرقم ويعيد قرار الخادم', () async {
      final fake = FakeAuthService()
        ..nationalIdAvailability['30001011234567'] = false;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      expect(await cubit.isNationalIdAvailable('30001011234567'), isFalse);
      expect(fake.isNationalIdAvailableCount, 1);
      expect(fake.lastIsNationalIdAvailableId, '30001011234567');
    });

    test('isSignupPhoneAvailable يمرّر الرقم ويعيد قرار الخادم', () async {
      final fake = FakeAuthService()
        ..signupPhoneAvailability['01123456789'] = false;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      expect(await cubit.isSignupPhoneAvailable('01123456789'), isFalse);
      expect(fake.isSignupPhoneAvailableCount, 1);
      expect(fake.lastIsSignupPhoneAvailablePhone, '01123456789');
    });

    test('أخطاء الفحص تُعاد كما هي ولا تُفسَّر كـ«متاح»', () async {
      const error = PostgrestException(
        message: 'TOO_MANY_LOOKUPS: slow down',
        code: 'P0001',
      );
      final fake = FakeAuthService()..nationalIdAvailableError = error;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      await expectLater(
        cubit.isNationalIdAvailable('30001011234567'),
        throwsA(same(error)),
      );
      expect(fake.isNationalIdAvailableCount, 1);
    });
  });
}

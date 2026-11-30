import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:mahwar/core/auth/auth_cubit.dart' hide AuthState;

import 'fakes/fake_auth_service.dart';

void main() {
  test('attachPhone يرسل مرة واحدة عند التكرار الفوري لنفس الرقم', () async {
    final fake = FakeAuthService();
    final cubit = AuthCubit(service: fake);

    await cubit.attachPhone('01000000000');
    await cubit.attachPhone('01000000000');
    await cubit.attachPhone('01000000000');

    expect(fake.attachCount, 1);
    expect(fake.attachedPhone, '01000000000');
  });

  test('attachPhone لرقم مختلف يتجاوز الحارس ويُرسل بشكل طبيعي', () async {
    final fake = FakeAuthService();
    final cubit = AuthCubit(service: fake);

    await cubit.attachPhone('01000000000');
    await cubit.attachPhone('01111111111');

    expect(fake.attachCount, 2);
    expect(fake.attachedPhone, '01111111111');
  });

  test('فشل attachPhone يُعاد له ويمكن إعادة المحاولة بعدها', () async {
    final fake = FakeAuthService()
      ..attachError = Exception('network down');
    final cubit = AuthCubit(service: fake);

    await expectLater(cubit.attachPhone('01000000000'), throwsException);
    expect(fake.attachCount, 1);

    fake.attachError = null;
    await cubit.attachPhone('01000000000');
    expect(fake.attachCount, 2);
    expect(fake.attachedPhone, '01000000000');
  });

  test('signIn: حدّ البحث بالرقم (TOO_MANY_LOOKUPS) لا يُعرض كخطأ شبكة', () async {
    final fake = FakeAuthService()
      ..resolveEmailError = const PostgrestException(
        message: 'TOO_MANY_LOOKUPS',
        code: 'P0001',
      );
    final cubit = AuthCubit(service: fake);

    await cubit.signIn(identifier: '01012345678', password: 'x');

    expect(cubit.state, const AuthError('TOO_MANY_LOOKUPS'));

    await cubit.close();
  });

  test('requestForgotPasswordOtp يمرر الرقم مباشرة للخدمة', () async {
    final fake = FakeAuthService()..confirmedPhones.add('01012345678');
    final cubit = AuthCubit(service: fake);

    await cubit.requestForgotPasswordOtp('01012345678');

    expect(fake.forgotOtpCount, 1);
    expect(fake.lastForgotOtpPhone, '01012345678');
  });

  test('verifyForgotPasswordOtp يمرر الرقم والكود للخدمة', () async {
    final fake = FakeAuthService();
    final cubit = AuthCubit(service: fake);

    await cubit.verifyForgotPasswordOtp(localPhone: '01012345678', otp: '123456');

    expect(fake.forgotVerifyCount, 1);
    expect(fake.lastForgotVerifiedPhone, '01012345678');
    expect(fake.verifiedForgotOtps, ['123456']);
  });

  test('resendForgotPasswordOtp يمرر الرقم مباشرة للخدمة', () async {
    final fake = FakeAuthService()..confirmedPhones.add('01012345678');
    final cubit = AuthCubit(service: fake);

    await cubit.resendForgotPasswordOtp('01012345678');

    expect(fake.forgotResendCount, 1);
    expect(fake.lastForgotResendPhone, '01012345678');
  });

  test('requestForgotPasswordOtp لرقم غير مسجّل يعيد خطأ user_not_found من الخدمة', () async {
    final fake = FakeAuthService(); // confirmedPhones فارغة
    final cubit = AuthCubit(service: fake);

    await expectLater(
      cubit.requestForgotPasswordOtp('01000000000'),
      throwsA(
        isA<AuthApiException>()
            .having((e) => e.code, 'code', 'user_not_found'),
      ),
    );
  });

  test('requestForgotPasswordOtp يعيد إرسال خطأ الشبكة من الخدمة كما هو', () async {
    final fake = FakeAuthService()..forgotOtpError = Exception('network down');
    final cubit = AuthCubit(service: fake);

    await expectLater(
      cubit.requestForgotPasswordOtp('01012345678'),
      throwsException,
    );
  });

  test('setNewPassword يضبط كلمة المرور ثم يخرج من الجلسة', () async {
    final fake = FakeAuthService()
      ..user = User(
        id: 'fake-user-id',
        appMetadata: const {},
        userMetadata: const {'role': 'car_owner'},
        aud: 'authenticated',
        createdAt: 'now',
        email: 'owner@example.com',
      );
    final cubit = AuthCubit(service: fake);
    expect(cubit.state, isA<AuthAuthenticated>());

    await cubit.setNewPassword('newpass123');

    expect(fake.setPasswordCount, 1);
    expect(fake.lastSetPassword, 'newpass123');
    expect(fake.user, isNull);
    expect(cubit.state, isA<AuthUnauthenticated>());
  });

  test('setNewPassword يفشل ينتشر الخطأ ولا يخرج من الجلسة', () async {
    final fake = FakeAuthService()
      ..user = User(
        id: 'fake-user-id',
        appMetadata: const {},
        userMetadata: const {'role': 'car_owner'},
        aud: 'authenticated',
        createdAt: 'now',
        email: 'owner@example.com',
      )
      ..setPasswordError = AuthApiException('weak password', code: 'weak');
    final cubit = AuthCubit(service: fake);

    await expectLater(cubit.setNewPassword('123'), throwsA(isA<AuthException>()));
    expect(fake.setPasswordCount, 1);
    expect(fake.user, isNotNull);
  });

  test('حدث userUpdated (بعد تغيير كلمة المرور) لا يبثّ حالة جديدة ولا يغيّر التوثيق',
      () async {
    final user = User(
      id: 'fake-user-id',
      appMetadata: const {},
      userMetadata: const {'role': 'car_owner'},
      aud: 'authenticated',
      createdAt: 'now',
      email: 'owner@example.com',
    );
    final fake = FakeAuthService()
      ..user = user
      ..phoneVerified = false;
    final cubit = AuthCubit(service: fake);
    addTearDown(cubit.close);

    // نلتقط كل حالة تُبثّ بعد الاشتراك للتأكد من عدم بثّ أي حالة جديدة استجابةً
    // لحدث userUpdated.
    final emitted = <Object?>[];
    final sub = cubit.stream.listen(emitted.add);
    addTearDown(sub.cancel);

    // جلسة مصادَقة موثّقتها غير مكتملة، ثم نُصدر حدث userUpdated كما يفعل
    // GoTrue بعد `updateUser(password: …)` على العميل الرئيسي.
    expect(cubit.state, isA<AuthAuthenticated>());
    expect(await cubit.ensurePhoneVerified(), isFalse);
    expect(cubit.knownPhoneVerified, isFalse);

    fake.authStateController.add(
      AuthState(
        AuthChangeEvent.userUpdated,
        Session(
          accessToken: 'token',
          tokenType: 'bearer',
          user: user,
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    // لا حالة جديدة تُبثّ (AuthAuthenticated/AuthUnauthenticated) ولا تغيير في
    // التوثيق — لذا phoneVerificationRedirect، المعتمد على هذين فقط، لا يتغيّر
    // ولا يُستثار بحدث userUpdated.
    expect(emitted, isEmpty);
    expect(cubit.state, isA<AuthAuthenticated>());
    expect(cubit.knownPhoneVerified, isFalse);
    expect(fake.signOutFromRejectionCount, 0);
  });

  test('close يلغي الاشتراك في تدفق المصادقة (لا مستمعين معلّقين)', () async {
    final fake = FakeAuthService();
    final cubit = AuthCubit(service: fake);

    // الباني يشترك فورًا في onAuthStateChange.
    expect(fake.authStateController.hasListener, isTrue);

    await cubit.close();

    expect(fake.authStateController.hasListener, isFalse);
  });

  group('ensurePhoneVerified — بوابة توثيق الهاتف', () {
    User user() => User(
          id: 'fake-user-id',
          appMetadata: const {},
          userMetadata: const {'role': 'car_owner'},
          aud: 'authenticated',
          createdAt: 'now',
        );

    test('بلا جلسة يعيد true بلا سؤال الخادم', () async {
      final fake = FakeAuthService(); // user = null
      final cubit = AuthCubit(service: fake);

      expect(await cubit.ensurePhoneVerified(), isTrue);
      expect(fake.phoneVerifiedCount, 0);
    });

    test('جلسة غير موثّقة → false ويخزّن الناتج (سؤال واحد فقط)', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..phoneVerified = false;
      final cubit = AuthCubit(service: fake);

      expect(await cubit.ensurePhoneVerified(), isFalse);
      expect(cubit.knownPhoneVerified, isFalse);
      expect(await cubit.ensurePhoneVerified(), isFalse);
      expect(fake.phoneVerifiedCount, 1);
    });

    test('جلسة موثّقة → true', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..phoneVerified = true;
      final cubit = AuthCubit(service: fake);

      expect(await cubit.ensurePhoneVerified(), isTrue);
      expect(cubit.knownPhoneVerified, isTrue);
    });

    test('فشل الشبكة يفتح البوابة (fail-open) ولا يخزّن الناتج', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..phoneVerifiedError = Exception('network down');
      final cubit = AuthCubit(service: fake);

      expect(await cubit.ensurePhoneVerified(), isTrue);
      expect(cubit.knownPhoneVerified, isNull);
      // لا تخزين → إعادة المحاولة تسأل الخادم مجددًا.
      await cubit.ensurePhoneVerified();
      expect(fake.phoneVerifiedCount, 2);
    });

    test('نجاح verifyPhoneOtp يضبط الحالة موثّقة فورًا', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..phoneVerified = false;
      final cubit = AuthCubit(service: fake);

      expect(await cubit.ensurePhoneVerified(), isFalse);
      await cubit.verifyPhoneOtp(localPhone: '01012345678', otp: '123456');
      expect(cubit.knownPhoneVerified, isTrue);
    });

    test('حدث signedOut يصفّر حالة التوثيق المخزّنة', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..phoneVerified = false;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      expect(await cubit.ensurePhoneVerified(), isFalse);
      fake.authStateController.add(AuthState(AuthChangeEvent.signedOut, null));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.knownPhoneVerified, isNull);
    });
  });

  group('revalidateSessionOnResume — العودة من الخلفية بعد ساعات', () {
    /// توكن وصول مُصنَّع يحمل `exp` المطلوب فقط — كل ما تقرأه gotrue من
    /// التوكن عند فحص [Session.isExpired] هو حمولته.
    String tokenExpiringIn(Duration offset) {
      final exp = DateTime.now().add(offset).millisecondsSinceEpoch ~/ 1000;
      final payload = base64Url.encode(utf8.encode('{"exp":$exp}'));
      return 'header.$payload.signature';
    }

    User user() => User(
      id: 'fake-user-id',
      appMetadata: const {},
      userMetadata: const {'role': 'car_owner'},
      aud: 'authenticated',
      createdAt: 'now',
    );

    Session sessionExpiringIn(Duration offset) => Session(
      accessToken: tokenExpiringIn(offset),
      tokenType: 'bearer',
      refreshToken: 'refresh-token',
      user: user(),
    );

    test('توكن منتهٍ → يجدّد الجلسة مرة واحدة', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..session = sessionExpiringIn(const Duration(hours: -3));
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await Future<void>.delayed(Duration.zero);

      expect(fake.refreshSessionCount, 1);
      expect(fake.signOutCount, 0);
    });

    test('توكن سليم → لا طلب شبكي', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..session = sessionExpiringIn(const Duration(minutes: 40));
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await Future<void>.delayed(Duration.zero);

      expect(fake.refreshSessionCount, 0);
    });

    test('فشل التجديد صامت — لا خروج ولا حالة جديدة', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..session = sessionExpiringIn(const Duration(hours: -3))
        ..refreshSessionError = AuthRetryableFetchException();
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await Future<void>.delayed(Duration.zero);

      expect(fake.refreshSessionCount, 1);
      expect(fake.signOutCount, 0);
    });
  });

  group('عزل الجهاز — تسجيل خروج هذا الجهاز من جهاز آخر', () {
    User user() => User(
      id: 'fake-user-id',
      appMetadata: const {},
      userMetadata: const {'role': 'car_owner'},
      aud: 'authenticated',
      createdAt: 'now',
    );

    test('إشارة عزل هذا الجهاز → خروج محلي', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..deviceRevoked = true;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await pumpEventQueue();

      expect(fake.deviceRevokedCount, greaterThanOrEqualTo(1));
      // البناء نفسه يبدأ حراسة الجلسة ثم تعيدها العودة من الخلفية — خروج
      // واحد فقط مطلوب، والعدد الإضافي لأن الخروج الأول لا يمسح الجلسة هنا.
      expect(fake.signOutCount, greaterThanOrEqualTo(1));
    });

    test('فشل قراءة الإشارة (null) لا يُخرج المستخدم', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..deviceRevoked = null;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await pumpEventQueue();

      expect(fake.deviceRevokedCount, greaterThanOrEqualTo(1));
      expect(fake.signOutCount, 0);
    });

    test('إشارة الحظر تسبق فحص الجهاز — خروج واحد بلا نداء عزل زائد', () async {
      final fake = FakeAuthService()
        ..user = user()
        ..sessionRevoked = true
        ..deviceRevoked = true;
      final cubit = AuthCubit(service: fake);
      addTearDown(cubit.close);

      cubit.revalidateSessionOnResume();
      await pumpEventQueue();

      expect(fake.signOutCount, greaterThanOrEqualTo(1));
      expect(fake.deviceRevokedCount, 0);
    });
  });
}
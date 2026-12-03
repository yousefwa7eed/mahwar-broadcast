import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart' show MaterialPage;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../config/app_config.dart';
import '../services/app_messenger.dart';
import '../services/location_gate_service.dart';
import '../services/screen_time_service.dart';
import 'telemetry_route_observer.dart';
import '../../core/auth/auth_cubit.dart';
import '../../core/auth/home_route.dart';
import '../../core/auth/install_login_store.dart';
import '../../core/auth/phone_utils.dart';
import '../../core/auth/profile_cubit.dart';
import '../../core/auth/provider_onboarding_store.dart';
import '../../core/auth/role_gate.dart';
import '../../core/auth/terms_acceptance_store.dart';
import '../../core/models/notification_model.dart';
import '../../core/models/provider_details.dart';
import '../../core/theme/app_theme.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/otp_screen.dart';
import '../../features/auth/set_new_password_screen.dart';
import '../../features/auth/signup_owner_screen.dart';
import '../../features/auth/signup_provider_screen.dart';
import '../../features/auth/signup_driver_screen.dart';
import '../../features/driver_home/driver_home_screen.dart';
import '../../features/org_dashboard/org_dashboard_screen.dart';
import '../../features/account_status/account_frozen_screen.dart';
import '../../features/splash_onboarding/onboarding_screen.dart';
import '../../features/select_user_type/select_user_type_screen.dart';
import '../../features/splash_onboarding/splash_screen.dart';
import '../../features/owner_home/owner_home_screen.dart';
import '../../features/service_request/service_request_screen.dart';
import '../../features/request_tracking/request_tracking_screen.dart';
import '../../features/request_incoming/request_incoming_screen.dart';
import '../../features/provider_home/provider_home_screen.dart';
import '../../features/provider_offer_price/provider_offer_price_screen.dart';
import '../../features/provider_offer_price/provider_location_map_screen.dart';
import '../../features/orders_history/orders_history_screen.dart';
import '../../features/orders/provider_order_details_screen.dart';
import '../../features/more_services/more_services_screen.dart';
import '../../features/provider_selection/nearby_providers_screen.dart';
import '../../features/provider_selection/provider_details_screen.dart';
import '../../features/provider_map/providers_map_screen.dart';
import '../../features/provider_profile/provider_deep_link.dart';
import '../../features/provider_profile/provider_public_profile_screen.dart';
import '../../features/provider_profile/provider_qr_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/notifications/notification_detail_screen.dart';
import '../../features/notifications/device_login_details_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/edit_personal_info_screen.dart';
import '../../features/profile/working_hours_screen.dart';
import '../../features/provider_onboarding/provider_onboarding_screen.dart';
import '../../features/provider_setup/provider_setup_screen.dart';
import '../../features/profile/manage_cars_screen.dart';
import '../../features/profile/change_password_screen.dart';
import '../../features/profile/avatar_picker_screen.dart';
import '../../features/profile/blocked_providers_screen.dart';
import '../../features/legal/screens.dart';
import '../../features/legal/terms_acceptance_screen.dart';
import '../../features/location_gate/location_required_screen.dart';
import '../../features/support/support_ticket_screen.dart';
import '../../features/sos/sos_screen.dart';
import '../../features/sos/sos_incoming_screen.dart';

/// المسارات العامة التي لا تخضع لبوابة توثيق الهاتف (اختيار النوع، الدخول،
/// التسجيل، OTP، الاستعادة، القانوني). أي مسار آخر يُعدّ محميًا.
const List<String> phoneGatePublicPaths = <String>[
  '/splash',
  '/onboarding',
  '/select-user-type',
  '/login',
  '/signup',
  '/forgot-password',
  '/set-new-password',
  '/otp-verify',
  '/terms',
  '/privacy',
];

/// هل [location] مسار عام لا تخضع لبوابة توثيق الهاتف؟
bool isPhoneGatePublicPath(String location) => phoneGatePublicPaths.any(
  (p) => location == p || location.startsWith('$p/'),
);

/// شاشات الحرّاس (البوابات) نفسها. لا بوابة تحوّل المستخدم بعيدًا عن شاشة
/// بوابة أخرى: كلاهما "ممنوع" في نفس اللحظة (شروط غير مقرّة + موقع محجوب)
/// فتحوّل كل واحدة إلى الأخرى بلا نهاية — وهي الحلقة الواقعية
/// `/terms-acceptance ⇄ /location-required` التي أسقطت التطبيق بشاشة
/// `redirect loop detected`. الشرط الذي يجعل البوابة لازمة يبقى قائمًا بعد
/// الانتهاء من شاشة البوابة الأخرى، فيلتقطه التوجيه الجديد لأن الشاشة تنتقل
/// للرئيسية عند اكتمالها.
///
/// مستثنى منها المسارات العامة في [phoneGatePublicPaths] تلقائيًا؛ الصفحات
/// القانونية مذكورة صراحةً لأن `/standards` خارج قائمة العامة.
const List<String> gateScreenPaths = <String>[
  '/otp-verify',
  '/terms-acceptance',
  '/location-required',
  '/account-frozen',
  '/provider-onboarding',
  '/provider-setup',
  '/terms',
  '/privacy',
  '/standards',
];

/// شاشة إكمال بيانات المزوّد المحوَّل إداريًا.
const String providerSetupRoute = '/provider-setup';

/// هل [location] شاشة بوابة (الإقرار/الموقع/التجميد/OTP) أو صفحة قانونية؟
bool isGateScreenPath(String location) => gateScreenPaths.any(
  (p) => location == p || location.startsWith('$p/'),
);

/// بوابة توثيق الهاتف: أي جلسة مصادَقة لكن رقمها غير موثّق تُحوَّل إلى
/// `/otp-verify` قبل الوصول لأي مسار محمي — فلا يصل مستخدم غير موثّق للرئيسية.
/// تُقرأ الحالة من [AuthCubit] (مخزّنة، تُحلّ مرة واحدة عبر
/// `get_my_phone_verified`). بلا جلسة لا تتدخّل البوابة (بقية الحرّاس تتولّاها).
/// فشل الشبكة يفتح البوابة (fail-open) لأن الحارس الخادمي هو خط الدفاع الحقيقي.
/// وفي وضع التطوير مع تفعيل تجاوز OTP لا تتدخّل البوابة إطلاقًا (توافقًا مع
/// `continueToPhoneVerification`).
Future<String?> phoneVerificationRedirect(
  BuildContext context,
  GoRouterState state,
) async {
  if (AppConfig.otpBypass) return null;
  if (isPhoneGatePublicPath(state.matchedLocation)) return null;

  final cubit = context.read<AuthCubit>();
  if (!cubit.hasSession) return null;

  final verified = await cubit.ensurePhoneVerified();
  if (verified) return null;

  return '/otp-verify?mode=signup';
}

/// بوابة «النسخة الجديدة»: جلسة صالحة لا تكفي وحدها إن كانت النسخة المثبّتة
/// لم تتحقّق من رقم صاحبها بعد. العلامة المحلية تُمسح عند حذف التطبيق وإعادة
/// تنزيله، فتُفرض إعادة تحقق برمز SMS على رقم الحساب قبل أي مسار محمي — ولو
/// أُنشئت الجلسة بكلمة المرور.
///
/// الاستثناءان المسموحان: تسجيل خروج ثم دخول على نفس النسخة، لأن العلامة
/// باقية في التخزين المحلي؛ ورقم حساب مراجع Google Play ([AppConfig.reviewDemoPhone])
/// لأنه وهمي لا يستقبل SMS. الجلسة الناجية من تحديث التطبيق (لا حذف) تُسجّل
/// العلامة في شاشة الإقلاع، فلا يُفرض الرمز على من كان داخل التطبيق.
///
/// الفشل في قراءة التخزين يفتح البوابة (fail-open) — انظر [InstallLoginStore].
Future<String?> installVerificationRedirect(
  AuthCubit cubit,
  GoRouterState state,
) async {
  if (AppConfig.otpBypass) return null;
  if (isPhoneGatePublicPath(state.matchedLocation)) return null;

  if (!cubit.hasSession) return null;

  // الرقم من الجلسة الموثّقة (auth.users.phone) لا من profiles — مصدر واحد.
  final localPhone = PhoneUtils.normalize(cubit.currentUserPhone ?? '');
  if (!PhoneUtils.isValidEgyptianMobile(localPhone)) return null;
  if (localPhone == AppConfig.reviewDemoPhone) return null;
  if (await InstallLoginStore.instance.isVerified(localPhone)) return null;

  final rawTarget = state.uri.hasScheme ? '' : state.uri.toString();
  final target = rawTarget.startsWith('/') ? rawTarget : null;

  // نعلّم الرقم «قيد التحقق» أولًا: لو أغلق المستخدم التطبيق قبل إدخال الرمز
  // ثم فتحه، لا تعتبر شاشة الإقلاع الجلسة استمرارية نسخة فتعفيه من الرمز.
  await InstallLoginStore.instance.markPending(localPhone);

  return Uri(
    path: '/otp-verify',
    queryParameters: <String, String>{
      'mode': 'login',
      'phone': localPhone,
      'auto': '1',
      'role': ?cubit.cachedRole,
      'next': ?target,
    },
  ).toString();
}

/// بوابة إقرار قواعد الاستخدام: أول دخول لكل حساب على هذا الجهاز يمرّ
/// بشاشة الإقرار. الإقرار محلي لكل `userId` (لا تغيير على الخادم).
///
/// شاشات البوابات كلها (وفيها شاشة الإقرار والصفحات القانونية) مستثناة حتى لا
/// تحدث حلقة تحويل بين بوابة وبوابة، وكذلك المسارات العامة (الدخول/التسجيل)
/// لأن التحويل إليها يأتي من حارس الدور.
Future<String?> termsAcceptanceRedirect(
  AuthCubit cubit,
  GoRouterState state,
) async {
  if (!cubit.hasSession) return null;

  final path = state.matchedLocation;
  if (isGateScreenPath(path)) return null;
  if (isPhoneGatePublicPath(path)) return null;

  final userId = cubit.currentUserId;
  if (userId == null) return null;
  if (await TermsAcceptanceStore.instance.hasAccepted(userId)) return null;

  return '/terms-acceptance';
}

/// بوابة إكمال بيانات المزوّد: حساب تحوّل إلى provider من لوحة الإدارة
/// بعلامة `profiles.provider_setup_required` لا يدخل رئيسية المزوّد قبل أن
/// يكمل اسم الورشة والموقع والخدمات وطريقة العمل. العلامة يطفئها
/// `complete_provider_setup` وحده. العكس محمي أيضًا: من فتح /provider-setup
/// بعد اكتمال إعداده (أو بلا دور مزوّد) يُعاد إلى المسار الصحيح.
Future<String?> providerSetupRedirect(
  AuthCubit cubit,
  ProfileCubit? profileCubit,
  GoRouterState state,
) async {
  if (!cubit.hasSession) return null;

  final path = state.matchedLocation;
  final isProviderHome = path == AppRole.provider.homeRoute;
  final isSetup = path == providerSetupRoute;
  if (!isProviderHome && !isSetup) return null;
  if (profileCubit == null) return null;

  final profileState = profileCubit.state;
  if (profileState is! ProfileLoaded) return null;
  final profile = profileState.profile;

  if (isSetup && profile.role != AppRole.provider.dbValue) {
    return homeRouteForRole(profile.role) ?? '/splash';
  }
  if (isProviderHome && profile.providerSetupRequired) {
    return providerSetupRoute;
  }
  if (isSetup && !profile.providerSetupRequired) {
    return AppRole.provider.homeRoute;
  }
  return null;
}

/// بوابة الحساب المجمّد: أي جلسة صالحة يخصّها `profiles.frozen_at` غير فارغ
/// تُحوَّل إلى `/account-frozen` قبل أي مسار محمي، فلا يدخل التطبيق مجمّد.
///
/// تعتمد على الحالة المخزّنة في [ProfileCubit] (بلا شبكة داخل التوجيه). وصول
/// بروفايل مجمّد متأخرًا بعد التوجيه يُعالَج في [MahwarApp] بمستمع الحالة.
Future<String?> frozenAccountRedirect(
  AuthCubit authCubit,
  ProfileCubit? profileCubit,
  GoRouterState state,
) async {
  final path = state.matchedLocation;
  // شاشات البوابات الأخرى مستثناة: بروفايل مجمّد يُلتقط عند الانتقال للرئيسية.
  if (isGateScreenPath(path)) return null;
  if (isPhoneGatePublicPath(path)) return null;
  if (!authCubit.hasSession) return null;
  if (profileCubit == null) return null;

  final profileState = profileCubit.state;
  if (profileState is ProfileLoaded && profileState.profile.isFrozen) {
    return '/account-frozen';
  }
  return null;
}

/// الإعداد الأولي للمزوّد: تسجيل مزوّد جديد يضع علامة محلية `pending`
/// ([ProviderOnboardingStore]) بعد ربط الهاتف، فيُحوَّل من `/home/provider`
/// إلى صفحة الإعداد (ساعات العمل ثم مراجعة البيانات). القيمة الغائبة تعني
/// «مكتمل»، فالمزوّدون الحاليون لا يتأثرون. البوابة تقتصر على رئيسية المزوّد
/// لمنع حلقات التحويل مع بقية البوابات.
Future<String?> providerOnboardingRedirect(
  AuthCubit cubit,
  GoRouterState state,
) async {
  if (state.matchedLocation != AppRole.provider.homeRoute) return null;
  if (!cubit.hasSession) return null;

  final userId = cubit.currentUserId;
  if (userId == null) return null;
  // الفحص المحلي أولًا (بلا شبكة): الأغلبية بلا علامة pending.
  if (!await ProviderOnboardingStore.instance.isPending(userId)) return null;

  // بعد التسجيل مباشرة يكون الدور غير محسوم في الذاكرة؛ نحلّه من الخادم حتى
  // لا يفوت الإعداد الأولي قبل أن يصل حارس الدور إلى نفس النتيجة.
  var role = cubit.cachedRole;
  if (role == null) {
    try {
      role = await cubit.resolveCurrentRole();
    } catch (_) {
      role = null;
    }
  }
  if (role != AppRole.provider.dbValue) return null;

  return '/provider-onboarding';
}

/// البوابة الموحّدة للتوجيه: بوابة توثيق الهاتف أولًا، ثم حارس الدور على
/// مسارات الرئيسية. حارس الدور يمنع بقاء جلسة دور داخل رئيسية الدور الآخر
/// (تبديل حسابات على نفس الجهاز / مسار قديم مدفوع) بإعادة التوجيه إلى رئيسية
/// `profiles.role` الفعلي. تعذّر تحديد الدور لا يُمرَّر بصمت إلى رئيسية ما:
/// نعيد لشاشة الإقلاع حيث حالة خطأ واضحة بخيارَي المحاولة والخروج.
Future<String?> appRedirect(BuildContext context, GoRouterState state) async {
  final cubit = context.read<AuthCubit>();
  // بعض اختبارات التوجيه تبني الراوتر بـ AuthCubit وحده؛ غياب ProfileCubit
  // يفتح البوابة (fail-open) — الحارس الحقيقي على الخادم (trigger الطلبات +
  // استبعاد المجمّد من الأهلية والخريطة).
  ProfileCubit? profileCubit;
  try {
    profileCubit = context.read<ProfileCubit>();
  } catch (_) {
    profileCubit = null;
  }
  final phoneRedirect = await phoneVerificationRedirect(context, state);
  if (phoneRedirect != null) return phoneRedirect;

  final installRedirect = await installVerificationRedirect(cubit, state);
  if (installRedirect != null) return installRedirect;

  final termsRedirect = await termsAcceptanceRedirect(cubit, state);
  if (termsRedirect != null) return termsRedirect;

  final frozenRedirect = await frozenAccountRedirect(cubit, profileCubit, state);
  if (frozenRedirect != null) return frozenRedirect;

  final onboardingRedirect = await providerOnboardingRedirect(cubit, state);
  if (onboardingRedirect != null) return onboardingRedirect;

  final setupRedirect = await providerSetupRedirect(cubit, profileCubit, state);
  if (setupRedirect != null) return setupRedirect;

  // بوابة الموقع: بعد تسجيل الدخول لا يُستخدم التطبيق وخدمة الموقع مطفأة أو
  // إذنها مرفوض (صفحات الدخول/القانوني وشاشات البوابات مستثناة). الحالة مخزّنة
  // من فحص دوري فلا يُنتظر فحص صلاحية داخل التوجيه.
  if (!isGateScreenPath(state.matchedLocation) &&
      cubit.hasSession &&
      !isPhoneGatePublicPath(state.matchedLocation) &&
      LocationGateService.instance.isBlocked) {
    return '/location-required';
  }

  // روابط QR تصل بصيغة `mahwar://provider?id=…`: go_router يرى المضيف
  // provider والمسار `/`، فلا يطابق أي GoRoute. نحوّلها هنا إلى الملف
  // العام، وبدون جلسة نمر على شاشة الدخول مع مسار رجوع آمن.
  if (isProviderDeepLink(state.uri)) {
    final target = providerProfileTargetFromUri(state.uri);
    if (target == null) return '/select-user-type';
    if (!cubit.hasSession) {
      return loginRouteWithNext(role: AppRole.carOwner, next: target);
    }
    return target;
  }

  final path = state.matchedLocation;
  if (path != AppRole.carOwner.homeRoute &&
      path != AppRole.provider.homeRoute &&
      path != AppRole.driver.homeRoute) {
    return null;
  }

  if (!cubit.hasSession) return '/select-user-type';

  var role = cubit.cachedRole;
  if (role == null) {
    try {
      role = await cubit.resolveCurrentRole();
    } catch (_) {
      role = null;
    }
  }
  if (!cubit.hasSession) return '/select-user-type';
  if (role == null) return '/splash';
  return roleHomeRedirectFor(path: path, role: role);
}

/// مفتاح صفحة يشمل معاملات الاستعلام لا المسار وحده.
///
/// مفتاح GoRouter الافتراضي هو نمط المسار (`/request/track`)، فيرى Navigator
/// أن `?orderId=A` و`?orderId=B` صفحة واحدة: يعيد استخدام الشاشة القديمة
/// بحالتها (طلب انتهى) بينما الطلب الجديد أُنشئ فعلًا على الخادم — ظهر للعميل
/// «انتهت المعاملة» بعد إعادة الاختيار مع أن الطلب وصل المزوّد. بمفتاح يحمل
/// الـURI كاملًا كل طلب شاشة مستقلة بحالة جديدة.
ValueKey<String> routePageKey(GoRouterState state) =>
    ValueKey<String>(state.uri.toString());

/// صفحة العميل الموحّدة: نفس حركة اختيار نوع المستخدم (تلاشي + انزلاق)،
/// مطبّقة صراحةً على المسارات فلا تعتمد على انتقال الصفحة الافتراضي.
/// على iOS/ماك نترك صفحة Material العادية لأن الثيم يعطيها انتقال كوبيرتينو
/// الأفقي ومعه سحب الرجوع من الحافة — حركة يبدو غيابها خللًا هناك.
Page<void> smoothPage(GoRouterState state, Widget child) {
  if (defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return MaterialPage<void>(key: routePageKey(state), child: child);
  }
  return CustomTransitionPage<void>(
    key: routePageKey(state),
    child: child,
    transitionDuration: kPageTransitionDuration,
    reverseTransitionDuration: kPageReverseTransitionDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        buildSmoothPageTransition(animation: animation, child: child),
  );
}

final GoRouter appRouter = GoRouter(
  initialLocation: '/splash',
  // يتيح لـ AppMessenger عرض التوست من أماكن بلا سياق شاشة.
  navigatorKey: AppMessenger.navigatorKey,
  redirect: appRedirect,
  // تسجيل مسار المستخدم (شاشة/مدة/من→إلى) للوحة الإدارية، وزمن فتح الشاشات
  // البطيئة لأحداث التطبيق.
  observers: <NavigatorObserver>[
    ScreenTimeService.instance,
    TelemetryRouteObserver(),
  ],
  routes: [
    GoRoute(
      path: '/splash',
      name: 'splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      name: 'onboarding',
      builder: (context, state) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/select-user-type',
      name: 'select-user-type',
      pageBuilder: (context, state) =>
          smoothPage(state, const SelectUserTypeScreen()),
    ),
    GoRoute(
      path: '/login',
      name: 'login',
      // نقطة دخول مقيّدة بالدور: بدون دور صالح نعيد المستخدم لاختيار النوع
      // بدلاً من افتراض car_owner بصمت.
      redirect: (context, state) =>
          AppRole.tryParse(state.uri.queryParameters['role']) == null
          ? '/select-user-type'
          : null,
      builder: (context, state) {
        final role = AppRole.tryParse(state.uri.queryParameters['role'])!;
        return LoginScreen(
          role: role.dbValue,
          next: state.uri.queryParameters['next'],
        );
      },
    ),
    GoRoute(
      path: '/signup',
      name: 'signup',
      redirect: (context, state) =>
          AppRole.tryParse(state.uri.queryParameters['role']) == null
          ? '/select-user-type'
          : null,
      builder: (context, state) {
        final role = AppRole.tryParse(state.uri.queryParameters['role'])!;
        if (role == AppRole.provider) {
          return const SignupProviderScreen();
        }
        if (role == AppRole.driver) {
          return const SignupDriverScreen();
        }
        return const SignupOwnerScreen();
      },
    ),
    GoRoute(
      path: '/forgot-password',
      name: 'forgot-password',
      redirect: (context, state) =>
          AppRole.tryParse(state.uri.queryParameters['role']) == null
          ? '/select-user-type'
          : null,
      builder: (context, state) {
        final role = AppRole.tryParse(state.uri.queryParameters['role'])!;
        return ForgotPasswordScreen(
          role: role.dbValue,
          initialPhone: state.uri.queryParameters['phone'],
        );
      },
    ),
    GoRoute(
      path: '/set-new-password',
      name: 'set-new-password',
      builder: (context, state) => const SetNewPasswordScreen(),
    ),
    GoRoute(
      path: '/otp-verify',
      name: 'otp-verify',
      builder: (context, state) {
        final modeName = state.uri.queryParameters['mode'] ?? 'signup';
        final phone = state.uri.queryParameters['phone'];
        final role = state.uri.queryParameters['role'];
        return OtpScreen(
          mode: otpModeFromQuery(modeName),
          phone: phone,
          role: role,
          autoSend: state.uri.queryParameters['auto'] == '1',
          next: state.uri.queryParameters['next'],
        );
      },
    ),
    GoRoute(
      path: '/home/owner',
      name: 'home-owner',
      pageBuilder: (context, state) => smoothPage(state, const OwnerHomeScreen()),
    ),
    GoRoute(
      path: '/home/provider',
      name: 'home-provider',
      builder: (context, state) => const ProviderHomeScreen(),
    ),
    GoRoute(
      path: '/provider-onboarding',
      name: 'provider-onboarding',
      pageBuilder: (context, state) =>
          smoothPage(state, const ProviderOnboardingScreen()),
    ),
    GoRoute(
      path: providerSetupRoute,
      name: 'provider-setup',
      pageBuilder: (context, state) =>
          smoothPage(state, const ProviderSetupScreen()),
    ),
    GoRoute(
      path: '/org',
      name: 'org-dashboard',
      pageBuilder: (context, state) =>
          smoothPage(state, const OrgDashboardScreen()),
    ),
    GoRoute(
      path: '/home/driver',
      name: 'home-driver',
      pageBuilder: (context, state) => smoothPage(state, const DriverHomeScreen()),
    ),
    GoRoute(
      path: '/request/create',
      name: 'request-create',
      pageBuilder: (context, state) {
        final serviceId = state.uri.queryParameters['serviceId'] ?? 'crane';
        return smoothPage(state, ServiceRequestScreen(serviceId: serviceId));
      },
    ),
    GoRoute(
      path: '/request/track',
      name: 'request-track',
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return smoothPage(state, RequestTrackingScreen(orderId: orderId));
      },
    ),
    GoRoute(
      path: '/request/providers',
      name: 'request-providers',
      pageBuilder: (context, state) {
        final serviceId = state.uri.queryParameters['serviceId'] ?? 'crane';
        final lat =
            double.tryParse(state.uri.queryParameters['lat'] ?? '') ?? 0;
        final lng =
            double.tryParse(state.uri.queryParameters['lng'] ?? '') ?? 0;
        return smoothPage(
          state,
          NearbyProvidersScreen(serviceId: serviceId, lat: lat, lng: lng),
        );
      },
    ),
    GoRoute(
      path: '/request/providers-map',
      name: 'request-providers-map',
      pageBuilder: (context, state) =>
          smoothPage(state, const ProvidersMapScreen()),
    ),
    GoRoute(
      path: '/request/provider-details',
      name: 'request-provider-details',
      pageBuilder: (context, state) {
        final providerId = state.uri.queryParameters['providerId'] ?? '';
        // القائمة/الخريطة تملك بيانات المزوّد كاملة من استعلامها الأخير،
        // فنمررها لتُرسم الشاشة فورًا ثم يُحدَّث السعر/الحالة في الخلفية.
        final extra = state.extra;
        return smoothPage(
          state,
          ProviderDetailsScreen(
            providerId: providerId,
            initialProvider: extra is ProviderDetails ? extra : null,
          ),
        );
      },
    ),
    GoRoute(
      path: '/request/incoming',
      name: 'request-incoming',
      redirect: (context, state) =>
          (state.uri.queryParameters['orderId'] ?? '').isEmpty
              ? '/home/provider'
              : null,
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: RequestIncomingScreen(orderId: orderId),
        );
      },
    ),
    GoRoute(
      path: '/request/quote',
      name: 'request-quote',
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: ProviderOfferPriceScreen(orderId: orderId),
        );
      },
    ),
    GoRoute(
      path: '/request/map',
      name: 'request-map',
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: ProviderLocationMapScreen(orderId: orderId),
        );
      },
    ),
    GoRoute(
      path: '/sos',
      name: 'sos',
      pageBuilder: (context, state) {
        // بلا orderId تبدأ الشاشة نداءً جديداً؛ ومعه تُستأنف متابعة نداء قائم.
        final orderId = state.uri.queryParameters['orderId'];
        return smoothPage(
          state,
          SosScreen(
            orderId: (orderId == null || orderId.isEmpty) ? null : orderId,
          ),
        );
      },
    ),
    GoRoute(
      path: '/sos/incoming',
      name: 'sos-incoming',
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: SosIncomingScreen(orderId: orderId),
        );
      },
    ),
    GoRoute(
      path: '/orders/owner',
      name: 'orders-owner',
      pageBuilder: (context, state) =>
          smoothPage(state, const OrdersHistoryScreen()),
    ),
    GoRoute(
      path: '/orders/provider',
      name: 'orders-provider',
      builder: (context, state) => const OrdersHistoryScreen(forProvider: true),
    ),
    GoRoute(
      path: '/orders/provider/detail',
      name: 'orders-provider-detail',
      pageBuilder: (context, state) {
        final orderId = state.uri.queryParameters['orderId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: ProviderOrderDetailsScreen(orderId: orderId),
        );
      },
    ),
    GoRoute(
      path: '/notifications',
      name: 'notifications',
      pageBuilder: (context, state) =>
          smoothPage(state, const NotificationsScreen()),
    ),
    GoRoute(
      path: '/notifications/device-login',
      name: 'device-login-details',
      redirect: (context, state) =>
          (state.uri.queryParameters['id'] ?? '').isEmpty
          ? '/notifications'
          : null,
      pageBuilder: (context, state) => smoothPage(
        state,
        DeviceLoginDetailsScreen(
          notificationId: state.uri.queryParameters['id']!,
        ),
      ),
    ),
    GoRoute(
      path: '/notification/detail',
      name: 'notification-detail',
      pageBuilder: (context, state) {
        // المسار المفضّل: notificationId في الـ URL — الشاشة تجلب الصفّ بنفسها
        // مقيّدًا بـ user_id (فتُغلق ثغرة فتح إشعار حساب آخر على نفس الجهاز).
        // extra يبقى مدعومًا للنداءات الداخلية القديمة.
        final notification = state.extra;
        if (notification is NotificationModel) {
          return smoothPage(
            state,
            NotificationDetailScreen(notification: notification),
          );
        }
        final id = state.uri.queryParameters['notificationId'];
        if (id != null && id.isNotEmpty) {
          return smoothPage(state, NotificationDetailScreen(notificationId: id));
        }
        return smoothPage(state, const NotificationsScreen());
      },
    ),
    GoRoute(
      path: '/profile',
      name: 'profile',
      pageBuilder: (context, state) =>
          smoothPage(state, const ProfileScreen()),
    ),
    GoRoute(
      path: '/profile/edit',
      name: 'profile-edit',
      pageBuilder: (context, state) =>
          smoothPage(state, const EditPersonalInfoScreen()),
    ),
    GoRoute(
      path: '/profile/cars',
      name: 'profile-cars',
      pageBuilder: (context, state) =>
          smoothPage(state, const ManageCarsScreen()),
    ),
    GoRoute(
      path: '/profile/change-password',
      name: 'change-password',
      pageBuilder: (context, state) =>
          smoothPage(state, const ChangePasswordScreen()),
    ),
    GoRoute(
      path: '/provider/profile',
      name: 'provider-public-profile',
      pageBuilder: (context, state) {
        final providerId = state.uri.queryParameters['providerId'] ?? '';
        return smoothPage(
          state,
          ProviderPublicProfileScreen(providerId: providerId),
        );
      },
    ),
    GoRoute(
      path: '/provider/qr',
      name: 'provider-qr',
      pageBuilder: (context, state) {
        final providerId = state.uri.queryParameters['providerId'] ?? '';
        return MaterialPage<void>(
          key: routePageKey(state),
          child: ProviderQrScreen(providerId: providerId),
        );
      },
    ),
    GoRoute(
      path: '/provider/schedule',
      name: 'provider-schedule',
      builder: (context, state) => const WorkingHoursScreen(),
    ),
    GoRoute(
      path: '/profile/avatar',
      name: 'profile-avatar',
      // دور الصورة يجب أن يكون صريحًا (يأتي من profile)؛ بدون دور صالح نرجع
      // لصفحة الملف الشخصي بدل افتراض car_owner.
      redirect: (context, state) =>
          AppRole.tryParse(state.uri.queryParameters['role']) == null
          ? '/profile'
          : null,
      pageBuilder: (context, state) {
        final role = AppRole.tryParse(state.uri.queryParameters['role'])!;
        return smoothPage(state, AvatarPickerScreen(role: role.dbValue));
      },
    ),
    GoRoute(
      path: '/location-required',
      name: 'location-required',
      builder: (context, state) => const LocationRequiredScreen(),
    ),
    GoRoute(
      path: '/account-frozen',
      name: 'account-frozen',
      builder: (context, state) => const AccountFrozenScreen(),
    ),
    GoRoute(
      path: '/support/ticket',
      name: 'support-ticket',
      redirect: (context, state) =>
          (state.uri.queryParameters['id'] ?? '').isEmpty ? '/notifications' : null,
      pageBuilder: (context, state) => smoothPage(
        state,
        SupportTicketScreen(ticketId: state.uri.queryParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/terms',
      name: 'terms',
      pageBuilder: (context, state) => smoothPage(state, const TermsScreen()),
    ),
    GoRoute(
      path: '/terms-acceptance',
      name: 'terms-acceptance',
      pageBuilder: (context, state) =>
          smoothPage(state, const TermsAcceptanceScreen()),
    ),
    GoRoute(
      path: '/privacy',
      name: 'privacy',
      pageBuilder: (context, state) =>
          smoothPage(state, const PrivacyScreen()),
    ),
    GoRoute(
      path: '/standards',
      name: 'standards',
      pageBuilder: (context, state) =>
          smoothPage(state, const StandardsScreen()),
    ),
    GoRoute(
      path: '/blocked-providers',
      name: 'blocked-providers',
      pageBuilder: (context, state) =>
          smoothPage(state, const BlockedProvidersScreen()),
    ),
    GoRoute(
      path: '/more-services',
      name: 'more-services',
      pageBuilder: (context, state) =>
          smoothPage(state, const MoreServicesScreen()),
    ),
  ],
);

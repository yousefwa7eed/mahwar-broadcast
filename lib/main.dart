import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'core/router/app_router.dart';
import 'core/config/app_config.dart';
import 'core/auth/auth_cubit.dart';
import 'core/auth/home_route.dart';
import 'core/auth/profile_cubit.dart';
import 'core/auth/secure_local_storage.dart';
import 'core/models/notification_model.dart';
import 'core/notifications/notification_cubit.dart';
import 'core/services/app_messenger.dart';
import 'core/services/app_version.dart';
import 'core/services/client_telemetry.dart';
import 'core/services/crash_reporter.dart';
import 'core/services/device_key.dart';
import 'core/services/location_gate_service.dart';
import 'core/services/order_alarm_service.dart';
import 'core/services/order_prefetch_service.dart';
import 'core/services/push_background_handler.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/screen_time_service.dart';
import 'core/services/service_type_directory.dart';
import 'core/services/sound_effects_service.dart';
import 'core/settings/app_settings_cubit.dart';
import 'core/settings/app_settings_state.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/input_lock_scope.dart';
import 'core/widgets/no_connection_screen.dart';
import 'l10n/app_localizations.dart';

/// Once-only migration: Supabase used to persist the session plaintext under
/// this key in SharedPreferences. Now the session lives in secure storage, so
/// this stale key is removed a single time. Safe to run even when the key is
/// already gone; the `supabase.auth.token-code-verifier` key is left untouched.
Future<void> clearLegacySharedPreferencesSessionKey() async {
  const legacySessionKey = 'sb-trgesfzojaoirutkkfcs-auth-token';
  const migrationMarkerKey = 'sb_legacy_session_key_cleared';

  final prefs = await SharedPreferences.getInstance();

  if (prefs.getBool(migrationMarkerKey) ?? false) {
    return;
  }

  await prefs.remove(legacySessionKey);
  await prefs.setBool(migrationMarkerKey, true);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // المحتوى بيعدّي تحت شريط الحالة وشريط الإيماءات (نمط الآيفون)، والألوان
  // تأتي من الشاشة نفسها بدل شريط أبيض منفصل من النظام.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await clearLegacySharedPreferencesSessionKey();
  await Firebase.initializeApp();
  // معالج الرسائل في الخلفية: منبّهات الطلب/النجدة تصل كحمولة بيانات خالصة
  // (لا يعرضها النظام تلقائياً) فيبنيها هو بإذن full-screen intent. يُسجَّل
  // قبل أي شيء آخر كي يعمل حتى لو أُغلق التطبيق سريعاً بعد الإقلاع.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  // تقارير الأعطال: أول شيء بعد Firebase حتى تلتقط أي فشل في بقية الإقلاع.
  await CrashReporter.start();

  // سرّ الجهاز يُحمَّل قبل تهيئة Supabase ليُرسَل مع كل طلب (خادم الطلبات
  // يربط الطلب بمنشئه ويرفض تعديله من جهاز آخر).
  await DeviceKey.instance.load();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
    headers: {'x-device-key': DeviceKey.instance.value!},
    // كل طلب Supabase يمرّ من هنا: الزمن والحالة يُقاسان بلا أي تعديل في
    // استدعاءات الشاشات (يغذّي أحداث التطبيق في لوحة المالك).
    httpClient: TelemetryHttpClient(),
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureLocalStorage(),
    ),
  );
  // مراقبة التجربة: الشبكة/المصادقة/الأخطاء/بطء الشاشات — بعد تهيئة Supabase
  // حتى تكون دفعات الأحداث قابلة للإرسال، وقبل الجلب المسبق حتى تُلتقط أي
  // مشكلة في الإقلاع نفسه.
  ClientTelemetry.instance.start();

  // اسم الخدمة داخل الإشعارات بلغة العارض (service_types.name_ar/name_en)
  // بدل الاسم العربي المحفوظ لحظة إنشاء الإشعار. يُحمَّل مرة واحدة في الخلفية،
  // وعند فشله نرجع تلقائيًا إلى metadata.service_name.
  NotificationModel.serviceTypeNameResolver = (id, isArabic) =>
      ServiceTypeDirectory.instance.nameFor(id, isArabic);
  ServiceTypeDirectory.instance.ensureLoaded();

  // مصدر واحد للإشعارات: يربطنا الـ PushNotificationService بالـ cubit
  // ليقدر يحدّث القائمة/الجرس بمجرد استلام إشعار دفع.
  final notificationCubit = NotificationCubit();
  PushNotificationService.instance.attach(notificationCubit);
  PushNotificationService.instance.initialize();

  // تتبّع الشاشات لجدول page_views. يُشغَّل هنا (لا من داخل الـ observer نفسه)
  // حتى تبقى الخدمة خاملة في اختبارات الـ widget التي تمرّر appRouter.
  ScreenTimeService.instance.start();

  // مؤثرات الطلب: تُفعّل هنا فقط فتبقى صامتة تماماً في الاختبارات.
  SoundEffectsService.instance.enable();

  // منبّه صمت المزوّد المحلي: يُهيّأ مرة واحدة (قناة بأقصى أهمية). لا شيء
  // يعمل في الخلفية — الجدولة تحدث فقط لحظة وصول نقطة موقع جديدة.
  unawaited(OrderAlarmService.instance.init());

  // الإصدار من pubspec.yaml: يُقرأ مرة واحدة ليظهر في شاشة الإقلاع والإعدادات.
  unawaited(AppVersion.instance.load());

  // بوابة الموقع العامة: فحص دوري لحالة الخدمة والإذن بعد الدخول. لا تُشغَّل
  // في الاختبارات حتى تبقى الصفحات قابلة للبناء بلا قنوات منصة.
  LocationGateService.instance.start();

  // جلب مسبق لطلبات الجلسة: يملأ ذاكرة قصيرة عند الدخول حتى تُرسم شاشات
  // الطلبات فورًا بدل شاشة تحميل، ويُفرَّغ عند الخروج (لا تسريب بين الحسابات).
  OrderPrefetchService.instance.start();

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AppSettingsCubit()),
        // مؤقّت الإبطال الدوري أثرٌ جانبي على مستوى العملية، فيُشغَّل هنا
        // صراحةً بدل أن يبدأ تلقائيًا داخل كل AuthCubit (يبقى الـ cubit خاليًا
        // من المؤقّتات في الاختبارات).
        BlocProvider(
          create: (_) =>
              AuthCubit(revocationPollInterval: const Duration(seconds: 90)),
        ),
        BlocProvider(create: (_) => ProfileCubit()..loadProfile()),
        BlocProvider(create: (_) => notificationCubit),
      ],
      child: const MahwarApp(),
    ),
  );

  // إذن الإشعارات يُطلب عند أول إقلاع — قبل الدخول حتى — لأن تأخيره حتى
  // الرئيسية يجعل «التطبيق مطلبش الإذن» أول انطباع للمستخدم، وبلا إذن يفشل
  // الدفع صامتاً بالكامل مهما سلم التوكن والخادم. الدالة أمينة للتكرار:
  // الممنوح لا شيء، والمرفوض ينبّه مرة واحدة لكل جلسة.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(PushNotificationService.instance.ensurePermission());
  });
}

class MahwarApp extends StatefulWidget {
  const MahwarApp({super.key});

  @override
  State<MahwarApp> createState() => _MahwarAppState();
}

class _MahwarAppState extends State<MahwarApp> with WidgetsBindingObserver {
  StreamSubscription<ProfileState>? _profileSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // الدَّور يُحسم من الخادم عبر ProfileCubit، فنجلب طلبات الجلسة بمجرد
    // وصوله — سجل الطلبات يصبح جاهزًا قبل أن يفتح المستخدم التبويب.
    _profileSubscription = context.read<ProfileCubit>().stream.listen((state) {
      if (state is ProfileLoaded) {
        _prefetchOrders();
        // بروفايل مجمّد يصل بعد اكتمال التوجيه: ننقله لبوابة التجميد فورًا بدل
        // أن يبقى داخل رئيسية لا يخدمها.
        if (state.profile.isFrozen) {
          appRouter.go('/account-frozen');
          return;
        }
        // تغيير الدور من لوحة الإدارة يصل عبر اشتراك Realtime على صف
        // البروفايل. نُحدّث دور الجلسة المخزّن فورًا ثم ننقل صاحبه إلى رئيسية
        // دوره الجديد — المزوّد المحوَّل يمرّ بعدها ببوابة /provider-setup.
        _followServerRoleChange(state.profile.role);
      }
    });
    // رسالة ضغط فتح بها التطبيق وهو مغلق → يتوجه مباشرة للطلب/الإشعارات.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final push = PushNotificationService.instance;
      push.handleInitialMessage();
      // إطلاق بارد من full-screen intent (نافذة المنبّه): لا لمس هنا — نقرأ
      // تفاصيل الإطلاق ونوجّه بعد أن يحسم الإقلاع جلسته.
      unawaited(OrderAlarmService.instance.handleInitialLaunch());
      // مستخدم مسجّل فعلًا → نعيد تسجيل توكن الجهاز (حتى لا يبقى بلا
      // إشعارات بعد دوران/حذف للتوكن) ونتأكد من إذن إشعارات النظام.
      push.ensureTokenSaved();
      push.ensurePermission();
      _prefetchOrders();
    });
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// جلب صامت لطلبات الدور الحالي في الخلفية — أي فشل يُتجاهل لأن الشاشات
  /// تجلب بنفسها وتعرض سكيليتون/أوفلاين حسب الحالة.
  void _prefetchOrders() {
    final state = context.read<ProfileCubit>().state;
    if (state is ProfileLoaded) {
      OrderPrefetchService.instance.prefetch(state.profile.role);
    }
  }

  /// دور جديد وصل من `profiles.role` خارج مسار الدخول (تحويل من اللوحة):
  /// نحدّث كاش الدور في AuthCubit، وننقل صاحبه إلى رئيسية دوره الجديد،
  /// فيمرّ المزوّد المحوَّل ببوابة إكمال البيانات قبل أي شاشة أخرى.
  /// لا تنقّل عند أول جلب للبروفايل (الدور السابق غير معروف بعد).
  void _followServerRoleChange(String? serverRole) {
    if (serverRole == null) return;
    final auth = context.read<AuthCubit>();
    final cached = auth.cachedRole;
    if (cached == null || cached == serverRole) return;

    final home = homeRouteForRole(serverRole);
    unawaited(auth.applyServerRole(serverRole));
    OrderPrefetchService.instance.prefetch(serverRole);
    if (home != null) appRouter.go(home);
  }

  /// الرجوع من الخلفية: تعليق النظام للتطبيق يُسقط socket الـ Realtime،
  /// والأحداث التي وقعت أثناء التعليق **لا يُعاد بثّها** — لذا نعيد الجلب من
  /// الخادم بدل الاعتماد على الاشتراك الحي:
  ///  - AuthCubit يتحقق من إشارة إبطال الجلسة فوراً بدل انتظار مؤقّته الدوري.
  ///  - قائمة الإشعارات (الجرس) تُحمَّل من جديد ويُعاد تأكيد الاشتراك.
  ///  - توكن الدفع يُعاد تسجيله إن مضت مهلته (يشفى بعد حذف/دوران).
  /// الشاشات المفتوحة تعيد جلب بياناتها بنفسها عبر مراقب دورة حياتها.
  /// المراقبة هنا لا داخل الـ cubits حتى تبقى قابلة للبناء في اختبارات
  /// الوحدة بلا WidgetsBinding.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    context.read<AuthCubit>().revalidateSessionOnResume();

    // أحداث Realtime أثناء التعليق لا يُعاد بثّها؛ تغيير الدور من اللوحة
    // أثناء وجود التطبيق في الخلفية يصل عبر هذا الجلب الصامت ثم يستدعي
    // _followServerRoleChange.
    unawaited(context.read<ProfileCubit>().loadProfile(silent: true));

    final notifications = context.read<NotificationCubit>();
    notifications.loadNotifications();
    notifications.subscribeToNotifications();

    PushNotificationService.instance.ensureTokenSaved();

    // قد تكون الطلبات تغيّرت أثناء التعليق — تحديث صامت لذاكرة الجلب المسبق.
    _prefetchOrders();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppSettingsCubit, AppSettingsState>(
      builder: (context, settings) {
        return MaterialApp.router(
          title: 'محور | Mahwar',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 350),
          themeAnimationCurve: Curves.easeInOutCubic,
          routerConfig: appRouter,
          // قصّ تكبير خط النظام (٠٫٩–١٫٣): الخط الكبير جداً كان يفجّر صفوف
          // البطاقات على الأجهزة الصغيرة/القديمة. القصّ هنا شامل لكل الشاشات،
          // والاختبارات تضخ الودجتات مباشرة بدونه للتحقق من المرونة الذاتية.
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            final isDark =
                settings.themeMode == ThemeMode.dark ||
                (settings.themeMode == ThemeMode.system &&
                    mediaQuery.platformBrightness == Brightness.dark);
            return MediaQuery(
              data: mediaQuery.copyWith(
                textScaler: mediaQuery.textScaler.clamp(
                  minScaleFactor: 0.9,
                  maxScaleFactor: 1.3,
                ),
              ),
              // شريط حالة شفاف فوق محتوى الشاشة نفسها: لون الخلفية والأيقونات
              // يتبعان وضع التطبيق، بدل شريط منفصل من النظام.
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: isDark
                      ? Brightness.light
                      : Brightness.dark,
                  // iOS: عكس أيقونات أندرويد — القيمة هنا وصف لخلفية الشريط.
                  statusBarBrightness: isDark
                      ? Brightness.dark
                      : Brightness.light,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: isDark
                      ? Brightness.light
                      : Brightness.dark,
                ),
                child: ConnectionGate(
                  child: InputLockScope(
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
          scaffoldMessengerKey: AppMessenger.messengerKey,
          locale: settings.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
        );
      },
    );
  }
}

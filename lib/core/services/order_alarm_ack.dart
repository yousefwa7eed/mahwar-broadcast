import 'package:shared_preferences/shared_preferences.dart';

/// إقرار «المزوّد فتح تفاصيل الطلب» — جسر تخزين مشترك بين واجهة التطبيق
/// ومعالج FCM في الخلفية (isolate منفصل لا يرى ذاكرة التطبيق).
///
/// المعالج الخلفي يعيد إرسال المنبّه مع كل إعادة دفع من الخادم (كل دقيقة).
/// بلا هذا الإقرار كان المنبّه سيرنّ فوق المزوّد وهو يكتب عرض السعر. الإقرار
/// يحمل **وقتاً** لا علامة أبدية: شاشة العرض تجدّده كل ٤٥ ثانية، فلو أُغلق
/// التطبيق وهو مفتوح عليها (فلا تجديد)، عاد المنبّه مع أول دفع تالٍ بدل
/// ضياعه — الطلب ما زال بانتظار ردّ.
const String _decisionKeyPrefix = 'alarm_decision_open_';

/// صلاحية الإقرار بدون تجديد — تغطي هامش مؤقّت التجديد (٤٥ث) بأمان.
const Duration alarmDecisionFreshness = Duration(seconds: 90);

/// وقت آخر إقرار مسجّل (ميلي ثانية) — للاختبار فقط.
Future<int?> readAlarmDecisionAt(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('$_decisionKeyPrefix$orderId');
  } catch (_) {
    return null;
  }
}

/// يسجّل/يجدّد أن تفاصيل الطلب مفتوحة الآن أمام المزوّد.
Future<void> markAlarmDecisionOpened(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      '$_decisionKeyPrefix$orderId',
      DateTime.now().millisecondsSinceEpoch,
    );
  } catch (_) {
    // بلا تخزين محلي يعود المنبّه مع الدفعة التالية — أسوأ الحالات إزعاج
    // إضافي، وليس طلباً ضائعاً.
  }
}

/// يمسح الإقرار: الشاشة أُغلقت بلا ردّ، فالمنبّه يعود مع أول دفع تالٍ.
Future<void> markAlarmDecisionClosed(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_decisionKeyPrefix$orderId');
  } catch (_) {}
}

/// هل تفاصيل الطلب مفتوحة الآن (وفق إقرار حديث)؟
Future<bool> isAlarmDecisionOpen(String orderId) async {
  final at = await readAlarmDecisionAt(orderId);
  if (at == null) return false;
  final age = DateTime.now().millisecondsSinceEpoch - at;
  return age >= 0 && age < alarmDecisionFreshness.inMilliseconds;
}

/// الحساب الذي سُجّل توكن جهازه آخر مرة — يمنع منبّه حساب قديم على جهاز
/// بدّل حساباته قبل أن يحذف الخادم توكنه.
const String _targetUserKey = 'alarm_target_user_id';

Future<void> markAlarmTargetUser(String userId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_targetUserKey, userId);
  } catch (_) {}
}

/// هل الرسالة تخصّ حساب هذا الجهاز؟ nullptr في التخزين (تثبيت قديم لم يسجّل
/// بعد) → لا نرنّ: جهاز مجهول الهوية أسوأ من عدم المنبّه.
Future<bool> alarmTargetsStoredUser(String userId) async {
  if (userId.isEmpty) return false;
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_targetUserKey) == userId;
  } catch (_) {
    return false;
  }
}

/// «إغلاق المنبّه» الذي ضغطه المزوّد لهذا الطلب — يُكتم حتى يفتح تفاصيله أو
/// ينتهي الطلب. نفس المفتاح يقرأه مستقبل FCM الأصلي (AlarmPrefs.kt) قبل أن
/// يبدأ خدمة الرنين، فلا يعود المنبّه من الدفعات التالية.
const String _mutedKeyPrefix = 'alarm_muted_';

Future<void> markAlarmMuted(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_mutedKeyPrefix$orderId', true);
  } catch (_) {}
}

Future<void> clearAlarmMuted(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_mutedKeyPrefix$orderId');
  } catch (_) {}
}

Future<bool> isAlarmMuted(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_mutedKeyPrefix$orderId') ?? false;
  } catch (_) {
    return false;
  }
}

/// علامة يكتبها مستقبل FCM الأصلي على أندرويد قبل أن يستيقظ معالج Dart
/// الخلفي: «هذه الدفعة تعاملت معها الخدمة الأصلية». إشعاران لنفس الطلب —
/// واحد من الخدمة الأمامية وواحد من المعالج الخلفي — كانا يظهران في الدرج
/// بصوتَي منبّه، والثاني يتجاهل كتم «إغلاق المنبّه».
///
/// غياب العلامة يعني أن المستقبل الأصلي لم يعمل (أو أن النظام رفض بدء
/// الخدمة): هنا فقط يعرض معالج Dart إشعاره البديل. الصلاحية [alarmNativeSeenFreshness]
/// تقصّر الأثر على الدفعة الحالية وتمنع علامة قديمة من كتم دفعة جديدة.
const String _nativeSeenKeyPrefix = 'alarm_native_seen_';
const Duration alarmNativeSeenFreshness = Duration(minutes: 10);

Future<bool> alarmHandledNatively(String orderId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    // المستقبل الأصلي يكتبها كـ long؛ إضافة shared_preferences تقرأها int.
    final at = prefs.getInt('$_nativeSeenKeyPrefix$orderId');
    if (at == null || at <= 0) return false;
    final age = DateTime.now().millisecondsSinceEpoch - at;
    return age >= 0 && age < alarmNativeSeenFreshness.inMilliseconds;
  } catch (_) {
    return false;
  }
}

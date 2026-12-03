import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/order_alarm_ack.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// جسر الإقرار بين واجهة التطبيق ومعالج FCM الخلفي: يمنع المنبّه من الرنين
/// فوق شاشة تفاصيل الطلب المفتوحة، وينتهي تلقائياً فلا يضيع طلب إن أُغلق التطبيق.
void main() {
  const orderId = 'a1b2c3d4-1111-2222-3333-444455556666';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('بلا إقرار: التفاصيل ليست مفتوحة', () async {
    expect(await isAlarmDecisionOpen(orderId), isFalse);
    expect(await readAlarmDecisionAt(orderId), isNull);
  });

  test('فتح التفاصيل يسجّل إقراراً وإغلاقها يمسحه', () async {
    await markAlarmDecisionOpened(orderId);
    expect(await isAlarmDecisionOpen(orderId), isTrue);

    await markAlarmDecisionClosed(orderId);
    expect(await isAlarmDecisionOpen(orderId), isFalse);
    expect(await readAlarmDecisionAt(orderId), isNull);
  });

  test('إقرار قديم يتجاوز الصلاحية يُعتبر مغلقاً (الطلب ما زال ينتظر)', () async {
    final stale = DateTime.now()
        .subtract(alarmDecisionFreshness + const Duration(seconds: 1))
        .millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'alarm_decision_open_$orderId': stale,
    });
    expect(await isAlarmDecisionOpen(orderId), isFalse);
  });

  test('إقرار كل طلب مستقل عن الآخر', () async {
    await markAlarmDecisionOpened(orderId);
    expect(await isAlarmDecisionOpen('other-order'), isFalse);
  });

  test('حارس الحساب: يرنّ فقط للجهاز الذي سجّل نفس المستخدم', () async {
    expect(await alarmTargetsStoredUser('user-1'), isFalse);

    await markAlarmTargetUser('user-1');
    expect(await alarmTargetsStoredUser('user-1'), isTrue);
    expect(await alarmTargetsStoredUser('user-2'), isFalse);
    expect(await alarmTargetsStoredUser(''), isFalse);
  });

  test('«إغلاق المنبه» يكتم الطلب حتى يُمسح أو تُفتح تفاصيله', () async {
    expect(await isAlarmMuted(orderId), isFalse);

    await markAlarmMuted(orderId);
    expect(await isAlarmMuted(orderId), isTrue);
    expect(await isAlarmMuted('other-order'), isFalse);

    await clearAlarmMuted(orderId);
    expect(await isAlarmMuted(orderId), isFalse);
  });

  test('علامة «الأصلي تعامل مع الدفعة» تمنع إشعار المعالج الخلفي المكرر',
      () async {
    expect(await alarmHandledNatively(orderId), isFalse);

    // المستقبل الأصلي يكتبها long بلا بادئة flutter. (نفس الملف/المنطق).
    SharedPreferences.setMockInitialValues({
      'alarm_native_seen_$orderId': DateTime.now().millisecondsSinceEpoch,
    });
    expect(await alarmHandledNatively(orderId), isTrue);
    expect(await alarmHandledNatively('other-order'), isFalse);

    // علامة أقدم من الصلاحية لا تكتم دفعة جديدة.
    SharedPreferences.setMockInitialValues({
      'alarm_native_seen_$orderId': DateTime.now()
          .subtract(alarmNativeSeenFreshness + const Duration(minutes: 1))
          .millisecondsSinceEpoch,
    });
    expect(await alarmHandledNatively(orderId), isFalse);
  });
}

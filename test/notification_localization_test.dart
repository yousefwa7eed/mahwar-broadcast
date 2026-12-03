// اختبارات توطين نصوص الإشعارات داخل التطبيق (من ملفات ARB).
//
// الغاية: أن يتطابق ما يعرضه التطبيق مع نص إشعارات الدفع المبني في
// supabase/functions/send-push-notification/notification_text.ts — نفس
// السلاسل العربية والإنجليزية — حتى لا تختلف الواجهة عن الإشعار المدفوع.
//
// لا تحتاج أي plugin (Firebase/Supabase): تُبنى نصوص ARB مباشرة عبر
// AppLocalizationsAr/AppLocalizationsEn.

import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/models/notification_model.dart';
import 'package:mahwar/l10n/app_localizations.dart';
import 'package:mahwar/l10n/app_localizations_ar.dart';
import 'package:mahwar/l10n/app_localizations_en.dart';

NotificationModel notif(
  String type, {
  Map<String, dynamic>? metadata,
  String? createdAt,
}) {
  return NotificationModel.fromJson({
    'id': '00000000-0000-0000-0000-000000000001',
    'user_id': '00000000-0000-0000-0000-000000000002',
    'type': type,
    'metadata': ?metadata,
    'created_at': ?createdAt,
  });
}

void main() {
  final AppLocalizations ar = AppLocalizationsAr();
  final AppLocalizations en = AppLocalizationsEn();

  tearDown(() => NotificationModel.serviceTypeNameResolver = null);

  // [type, arTitle, arBody, enTitle, enBody] — أنواع لا تعتمد على metadata.
  const simple = <List<String>>[
    [
      'order_confirmed',
      'تم تأكيد الطلب',
      'وافق العميل على عرضك — يمكنك بدء التنفيذ',
      'Order confirmed',
      'The customer accepted your offer — you can start the job',
    ],
    [
      'order_cancelled',
      'تم إلغاء الطلب',
      'تم إلغاء هذا الطلب',
      'Order cancelled',
      'This order was cancelled',
    ],
    [
      'order_completed',
      'تم إتمام الطلب',
      'تم إتمام خدمة الطلب بنجاح',
      'Order completed',
      'The order service was completed successfully',
    ],
    [
      'order_completion_request',
      'أكّد إغلاق الطلب',
      'المزوّد أكّد إنه خلّص الخدمة. أكّد الإغلاق، أو بلّغ لو فيه مشكلة — الطلب معلّق لحد ردّك.',
      'Confirm order closure',
      'The provider says the service is done. Confirm the closure, or report a problem — the order stays pending until you respond.',
    ],
    [
      'order_completion_reminder',
      'طلبك لسه معلّق',
      'من فضلك أكّد إغلاق طلبك — مش هتقدر تطلب خدمة جديدة غير لما يتقفل.',
      'Your order is still pending',
      "Please confirm the closure of your order — you can't request a new service until it's closed.",
    ],
    [
      'shift_started',
      'بدء ساعات العمل',
      'بدأت ساعات عملك — أنت الآن متاح أمام العملاء',
      'Work hours started',
      'Your working hours have started — you are now available to customers',
    ],
    [
      'shift_ended',
      'انتهاء ساعات العمل',
      'انتهت ساعات عملك — أصبحت الآن غير متاح',
      'Work hours ended',
      'Your working hours have ended — you are now unavailable',
    ],
    [
      'new_message',
      'رسالة جديدة',
      'وصلتك رسالة جديدة',
      'New message',
      'You received a new message',
    ],
    [
      'price_change_expired',
      'انتهت مهلة تعديل السعر',
      'انتهت مهلة الرد على طلب تعديل السعر — يمكن للمزوّد الإكمال بالسعر الأصلي أو الانسحاب.',
      'Price change expired',
      'The response window for the price change expired — the provider can continue at the original price or withdraw.',
    ],
    [
      'order_withdrawn_after_inspection',
      'اعتذر المزوّد عن الطلب',
      'انسحب المزوّد بعد الكشف على المشكلة. يمكنك اختيار مزوّد آخر لإكمال الطلب.',
      'Provider withdrew',
      'The provider withdrew after inspecting the problem. You can choose another provider to complete the order.',
    ],
    [
      'order_location_required',
      'طلبك يحتاج موقعك',
      'الطلب مؤكد ولم يصلنا موقعك — افتح التطبيق وفعّل خدمة الموقع لإكمال الطلب.',
      'Your order needs your location',
      'The order is confirmed but we have no location from you — open the app and turn on location to complete it.',
    ],
    [
      'order_cancel_pending',
      'العميل على وشك إلغاء الطلب',
      'لم يصلنا تحديث لموقعك منذ 15 دقيقة. افتح التطبيق الآن قبل أن يلغي العميل الطلب.',
      'The customer is about to cancel',
      'We have not received a location update from you for 15 minutes. Open the app now before the customer cancels.',
    ],
    [
      'order_route_reminder',
      'تأكد إنك رايح للعميل',
      'تحركك مش بيقرّبك من موقع العميل. راجع الاتجاه قبل ما المشوار يطول.',
      'Check your route to the customer',
      'Your movement is not getting you closer to the customer. Check the route before the trip takes longer.',
    ],
    [
      'order_provider_wandering',
      'المزوّد مش بيقرب منك',
      'المزوّد بيتحرك لكنه مش بيقرب من موقعك. تقدر تتصل بيه أو تلغي الطلب وتختار مزوّد تاني.',
      'The provider is not getting closer',
      'The provider is moving but not towards your location. Call them, or cancel the order and choose another provider.',
    ],
    [
      'new_device_login',
      'دخول من جهاز جديد',
      'تم تسجيل الدخول إلى حسابك من جهاز جديد. الطلبات تُدار من الجهاز الذي أنشأها.',
      'New device sign-in',
      'Your account was signed in from a new device. Orders are managed from the device that created them.',
    ],
    [
      'provider_verified',
      'مبروك — ورشتك بقت موثّقة في محور',
      'حصلت على علامة التوثيق وعضوية محور من أول يوم — أنت دلوقتي مزوّد موثّق وعضو مؤسس، وأي طلب قريب منك هيوصلّك على طول. يارب دايماً في الشغل.',
      'Congrats — your workshop is verified on Mahwar',
      "You've earned the verification badge and Mahwar founding membership — you're now a verified provider and a founding member, and nearby orders will reach you right away.",
    ],
    [
      'some_unknown_type',
      'إشعار جديد',
      'يوجد تحديث جديد لتطبيق محور',
      'New notification',
      'There is a new update for Mahwar',
    ],
  ];

  test('الأنواع البسيطة تُعرض بالعربية والإنجليزية (عنوان + نص)', () {
    for (final c in simple) {
      final n = notif(c[0], metadata: const {});
      expect(n.localizedTitle(ar), c[1], reason: 'ar title ${c[0]}');
      expect(n.localizedBody(ar), c[2], reason: 'ar body ${c[0]}');
      expect(n.localizedTitle(en), c[3], reason: 'en title ${c[0]}');
      expect(n.localizedBody(en), c[4], reason: 'en body ${c[0]}');
    }
  });

  test('order_cancelled: السبب الإداري يظهر كما هو (by = admin)', () {
    final n = notif('order_cancelled', metadata: const {
      'by': 'admin',
      'admin_note': 'إلغاء إداري: تكرار طلبات وهمية',
    });
    expect(n.localizedTitle(ar), 'تم إلغاء الطلب');
    expect(n.localizedBody(ar), 'إلغاء إداري: تكرار طلبات وهمية');
    expect(n.localizedBody(en), 'إلغاء إداري: تكرار طلبات وهمية');

    final noNote = notif('order_cancelled', metadata: const {'by': 'admin'});
    expect(noNote.localizedBody(ar), 'تم إلغاء هذا الطلب');

    final byOwner = notif('order_cancelled', metadata: const {'by': 'owner'});
    expect(byOwner.localizedBody(ar), 'قام العميل بإلغاء الطلب');
  });

  test('new_order: اسم الخدمة من service_types ثم metadata ثم حذف اللاحقة', () {
    NotificationModel.serviceTypeNameResolver = (id, isArabic) => id == 'electric'
        ? (isArabic ? 'كهرباء' : 'Electricity')
        : null;

    final dbFirst = notif('new_order', metadata: const {
      'service_type_id': 'electric',
      'service_name': 'سباكة',
    });
    expect(dbFirst.localizedTitle(ar), 'طلب جديد');
    expect(dbFirst.localizedTitle(en), 'New order');
    expect(dbFirst.localizedBody(ar), 'لديك طلب جديد: كهرباء');
    expect(dbFirst.localizedBody(en), 'You have a new order: Electricity');

    final metaOnly = notif('new_order', metadata: const {'service_name': 'سباكة'});
    expect(metaOnly.localizedBody(ar), 'لديك طلب جديد: سباكة');
    // بلا resolver يقع الاسم العربي المحفوظ كما هو.
    expect(metaOnly.localizedBody(en), 'You have a new order: سباكة');

    final none = notif('new_order', metadata: const {});
    expect(none.localizedBody(ar), 'لديك طلب جديد');
    expect(none.localizedBody(en), 'You have a new order');
  });

  test('price_offer: مع مزوّد وسعر وخدمة، باللغتين', () {
    final n = notif('price_offer', metadata: const {
      'provider_name': 'أحمد',
      'price': 150,
      'service_name': 'كهرباء',
    });
    expect(n.localizedTitle(ar), 'عرض سعر جديد');
    expect(n.localizedBody(ar), 'أحمد قدم عرض سعر 150 ج.م لطلب كهرباء');
    expect(n.localizedTitle(en), 'New price offer');
    expect(n.localizedBody(en), 'أحمد offered a price of 150 EGP for كهرباء');

    final noService = notif('price_offer', metadata: const {
      'provider_name': 'أحمد',
      'price': 100,
    });
    expect(noService.localizedBody(ar), 'أحمد قدم عرض سعر 100 ج.م');
    expect(noService.localizedBody(en), 'أحمد offered a price of 100 EGP');

    final noProvider = notif('price_offer', metadata: const {'price': 100});
    expect(noProvider.localizedBody(ar), 'تم استلام عرض سعر جديد');
    expect(noProvider.localizedBody(en), 'A new price offer was received');
  });

  test('order_rejected: مع مزوّد وبدونه', () {
    final withProvider = notif('order_rejected', metadata: const {'provider_name': 'خالد'});
    expect(withProvider.localizedBody(ar), 'تم رفض الطلب من خالد');
    expect(withProvider.localizedBody(en), 'The order was rejected by خالد');

    final without = notif('order_rejected', metadata: const {});
    expect(without.localizedBody(ar), 'تم رفض الطلب');
    expect(without.localizedBody(en), 'The order was rejected');
  });

  test('order_rejected by=owner: نص موجّه للمزوّد', () {
    final n = notif('order_rejected', metadata: const {'by': 'owner'});
    expect(n.localizedTitle(ar), 'تم رفض عرضك');
    expect(n.localizedTitle(en), 'Your offer was rejected');
    expect(n.localizedBody(ar), 'رفض العميل عرضك');
    expect(n.localizedBody(en), 'The customer rejected your offer');

    final fromProvider = notif('order_rejected', metadata: const {'by': 'provider'});
    expect(fromProvider.localizedTitle(ar), 'تم رفض الطلب');
    expect(fromProvider.localizedBody(ar), 'تم رفض الطلب');
  });

  test('order_cancelled by=owner: نص موجّه للمزوّد، وtimeout يبقى عاماً', () {
    final byOwner = notif('order_cancelled', metadata: const {'by': 'owner'});
    expect(byOwner.localizedBody(ar), 'قام العميل بإلغاء الطلب');
    expect(byOwner.localizedBody(en), 'The customer cancelled the order');

    final timeout = notif('order_cancelled', metadata: const {'by': 'timeout'});
    expect(timeout.localizedBody(ar), 'تم إلغاء هذا الطلب');
    expect(timeout.localizedBody(en), 'This order was cancelled');
  });

  test('تنبيهات الحركة: الواقف يعرض الدقائق، وغيره نص ثابت', () {
    final stationary = notif('order_provider_stationary', metadata: const {'minutes': 12});
    expect(stationary.localizedTitle(ar), 'المزوّد واقف في مكانه');
    expect(
      stationary.localizedBody(ar),
      'موقع المزوّد مش بيتحرك من 12 دقيقة. تقدر تتصل بيه تطمن أو تستنى شوية.',
    );
    expect(
      stationary.localizedBody(en),
      "The provider's location has not moved for 12 minutes. You can call them or wait a little longer.",
    );

    final reminder = notif('order_stationary_reminder', metadata: const {'minutes': 9});
    expect(reminder.localizedTitle(en), 'The customer is waiting — still parked?');
    expect(
      reminder.localizedBody(ar),
      'موقعك مش بيتحرك من 9 دقيقة والطلب لسه شغال. حرّك العربية أو اتصل بالعميل تطمنه.',
    );
    expect(
      reminder.localizedBody(en),
      'Your location has not moved for 9 minutes and the order is still active. '
      'Start moving or call the customer.',
    );
  });

  test('rating_received: مع قيمة وبدونها (بما فيها 0)', () {
    final four = notif('rating_received', metadata: const {'rating': 4});
    expect(four.localizedTitle(ar), 'تقييم جديد');
    expect(four.localizedBody(ar), 'حصلت على تقييم 4 من 5');
    expect(four.localizedBody(en), 'You received a rating of 4 out of 5');

    final zero = notif('rating_received', metadata: const {'rating': 0});
    expect(zero.localizedBody(ar), 'حصلت على تقييم 0 من 5');

    final none = notif('rating_received', metadata: const {});
    expect(none.localizedBody(ar), 'حصلت على تقييم جديد');
    expect(none.localizedBody(en), 'You received a new rating');
  });

  test('تعديل السعر: الطلب/الموافقة/الرفض/الإكمال بالمبالغ، باللغتين', () {
    final request = notif('price_change_request', metadata: const {
      'old_price': 200,
      'new_price': 350,
    });
    expect(request.localizedTitle(ar), 'طلب تعديل السعر');
    expect(
      request.localizedBody(ar),
      'المزوّد طلب تعديل السعر من 200 ج.م إلى 350 ج.م. راجع السبب وقرّر خلال 10 دقائق.',
    );
    expect(request.localizedTitle(en), 'Price change request');
    expect(
      request.localizedBody(en),
      'The provider asked to change the price from 200 EGP to 350 EGP. '
      'Review the reason and decide within 10 minutes.',
    );

    final approved = notif('price_change_approved', metadata: const {'new_price': 350});
    expect(approved.localizedTitle(ar), 'تمت الموافقة على تعديل السعر');
    expect(approved.localizedBody(ar), 'وافق العميل على السعر الجديد 350 ج.م — أكمل التنفيذ');
    expect(
      approved.localizedBody(en),
      'The customer approved the new price of 350 EGP — continue the job',
    );

    final rejected = notif('price_change_rejected', metadata: const {'new_price': 350});
    expect(rejected.localizedTitle(ar), 'تم رفض تعديل السعر');
    expect(
      rejected.localizedBody(ar),
      'رفض العميل السعر الجديد 350 ج.م. اختر: أكمل بالسعر الأصلي أو انسحب.',
    );
    expect(
      rejected.localizedBody(en),
      'The customer rejected the new price of 350 EGP. '
      'Choose: continue at the original price or withdraw.',
    );

    final continued = notif('price_change_continued', metadata: const {'price': 200});
    expect(continued.localizedTitle(ar), 'المزوّد سيكمل العمل');
    expect(continued.localizedBody(ar), 'أبلغ المزوّد أنه سيكمل بالسعر الأصلي 200 ج.م');
    expect(
      continued.localizedBody(en),
      'The provider confirmed they will continue at the original price of 200 EGP',
    );
  });

  test('support_reply: عنوان تذكرة وبدونه (رد الإدارة على تذكرة الدعم)', () {
    final withSubject = notif('support_reply', metadata: const {
      'ticket_id': '00000000-0000-0000-0000-000000000009',
      'subject': 'مشكلة في الطلب',
    });
    expect(withSubject.localizedTitle(ar), 'رد على تذكرتك');
    expect(withSubject.localizedTitle(en), 'Reply to your ticket');
    expect(
      withSubject.localizedBody(ar),
      'ردّت الإدارة على تذكرتك «مشكلة في الطلب». اضغط لعرض الرد.',
    );
    expect(
      withSubject.localizedBody(en),
      'The team replied to your ticket “مشكلة في الطلب”. Tap to see the reply.',
    );
    expect(withSubject.supportTicketId, '00000000-0000-0000-0000-000000000009');

    final noSubject = notif('support_reply', metadata: const {});
    expect(noSubject.localizedBody(ar), 'ردّت الإدارة على تذكرتك. اضغط لعرض الرد.');
    expect(
      noSubject.localizedBody(en),
      'The team replied to your ticket. Tap to see the reply.',
    );
    expect(noSubject.supportTicketId, isNull);
  });

  test('broadcast: العربية من title/body والإنجليزية تفضّل *_en', () {
    final n = notif('broadcast', metadata: const {'title': 'عرض', 'body': 'خصم'});
    expect(n.localizedTitle(ar), 'عرض');
    expect(n.localizedBody(ar), 'خصم');
    expect(n.localizedTitle(en), 'عرض');
    expect(n.localizedBody(en), 'خصم');

    final bilingual = notif('broadcast', metadata: const {
      'title': 'عرض',
      'body': 'خصم',
      'title_en': 'Offer',
      'body_en': 'Discount',
    });
    expect(bilingual.localizedTitle(en), 'Offer');
    expect(bilingual.localizedBody(en), 'Discount');

    final empty = notif('broadcast', metadata: const {});
    expect(empty.localizedTitle(ar), 'إشعار');
    expect(empty.localizedBody(ar), '');
    expect(empty.localizedTitle(en), 'Notification');
    expect(empty.localizedBody(en), '');
  });

  test('timeAgo حسب لغة العارض وضد مرجع asOf', () {
    final n = notif('new_message', createdAt: '2026-09-15T10:30:00+00:00');

    DateTime at(int h, int m, int s) => DateTime.parse(
        '2026-09-15T${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}+00:00');

    expect(n.timeAgo(at(10, 30, 12), ar), 'الآن');
    expect(n.timeAgo(at(10, 30, 12), en), 'Just now');

    expect(n.timeAgo(at(10, 35, 0), ar), 'منذ 5 دقيقة');
    expect(n.timeAgo(at(10, 35, 0), en), '5 minutes ago');

    expect(n.timeAgo(at(11, 30, 0), ar), 'منذ 1 ساعة');
    expect(n.timeAgo(at(11, 30, 0), en), '1 hours ago');

    final twoDays = DateTime.parse('2026-09-17T10:30:00+00:00');
    expect(n.timeAgo(twoDays, ar), 'منذ 2 يوم');
    expect(n.timeAgo(twoDays, en), '2 days ago');
  });

  test('timeAgo بلا l10n يبقى عربيًا (توافق الاختبارات المعزولة)', () {
    final n = notif('new_message', createdAt: '2026-09-15T10:30:00+00:00');
    expect(n.timeAgo(DateTime.parse('2026-09-15T11:30:00+00:00')), 'منذ 1 ساعة');
  });

  test('resolveServiceName: سلسلة الاحتياط مطابقة لدالة الحافة', () {
    expect(NotificationModel.resolveServiceName(const {'service_name': 'ب'}, 'أ'), 'أ');
    expect(NotificationModel.resolveServiceName(const {'service_name': 'ب'}, null), 'ب');
    expect(NotificationModel.resolveServiceName(const {}, null), isNull);
    expect(NotificationModel.resolveServiceName(const {'service_name': '   '}, ''), isNull);
    expect(NotificationModel.resolveServiceName(null, null), isNull);
  });
}

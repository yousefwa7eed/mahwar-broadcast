// Unit tests for notification_text.ts.
//
// Runnable with Node's built-in test runner (Node 22.18+ / 24, TypeScript type
// stripping is on by default):
//   node --test supabase/functions/send-push-notification/notification_text_test.ts
// It is also Deno-compatible (node:test / node:assert via Deno's node compat).
//
// This file is NOT imported by index.ts, so it is not bundled on deploy.

import { test } from "node:test";
import assert from "node:assert/strict";
import {
  buildTitleBody,
  normalizeLanguage,
  resolveServiceName,
} from "./notification_text.ts";

// type, arTitle, arBody, enTitle, enBody (types with no metadata dependency)
const simpleCases: Array<[string, string, string, string, string]> = [
  [
    "order_confirmed",
    "تم تأكيد الطلب",
    "وافق العميل على عرضك — يمكنك بدء التنفيذ",
    "Order confirmed",
    "The customer accepted your offer — you can start the job",
  ],
  [
    "order_cancelled",
    "تم إلغاء الطلب",
    "تم إلغاء هذا الطلب",
    "Order cancelled",
    "This order was cancelled",
  ],
  [
    "order_completed",
    "تم إتمام الطلب",
    "تم إتمام خدمة الطلب بنجاح",
    "Order completed",
    "The order service was completed successfully",
  ],
  [
    "order_completion_request",
    "أكّد إغلاق الطلب",
    "المزوّد أكّد إنه خلّص الخدمة. أكّد الإغلاق، أو بلّغ لو فيه مشكلة — الطلب معلّق لحد ردّك.",
    "Confirm order closure",
    "The provider says the service is done. Confirm the closure, or report a problem — the order stays pending until you respond.",
  ],
  [
    "order_completion_reminder",
    "طلبك لسه معلّق",
    "من فضلك أكّد إغلاق طلبك — مش هتقدر تطلب خدمة جديدة غير لما يتقفل.",
    "Your order is still pending",
    "Please confirm the closure of your order — you can't request a new service until it's closed.",
  ],
  [
    "shift_started",
    "بدء ساعات العمل",
    "بدأت ساعات عملك — أنت الآن متاح أمام العملاء",
    "Work hours started",
    "Your working hours have started — you are now available to customers",
  ],
  [
    "shift_ended",
    "انتهاء ساعات العمل",
    "انتهت ساعات عملك — أصبحت الآن غير متاح",
    "Work hours ended",
    "Your working hours have ended — you are now unavailable",
  ],
  ["new_message", "رسالة جديدة", "وصلتك رسالة جديدة", "New message", "You received a new message"],
  [
    "price_change_expired",
    "انتهت مهلة تعديل السعر",
    "انتهت مهلة الرد على طلب تعديل السعر — يمكن للمزوّد الإكمال بالسعر الأصلي أو الانسحاب.",
    "Price change expired",
    "The response window for the price change expired — the provider can continue at the original price or withdraw.",
  ],
  [
    "order_withdrawn_after_inspection",
    "اعتذر المزوّد عن الطلب",
    "انسحب المزوّد بعد الكشف على المشكلة. يمكنك اختيار مزوّد آخر لإكمال الطلب.",
    "Provider withdrew",
    "The provider withdrew after inspecting the problem. You can choose another provider to complete the order.",
  ],
  [
    "sos_request",
    "نداء نجدة فوري",
    "عميل قريب يحتاج ونش الآن. اقبل أو ارفض فوراً.",
    "Instant rescue call",
    "A nearby owner needs a tow truck now. Accept or decline immediately.",
  ],
  [
    "sos_accepted",
    "مزوّد في طريقك",
    "تم قبول طلب النجدة، سيتصل بك المزوّد.",
    "A provider is on the way",
    "Your rescue request was accepted. The provider will call you.",
  ],
  [
    "sos_failed",
    "لا يوجد مزوّد متاح",
    "لم يرد أي مزوّد على نداء النجدة. جرّب أرقام الأوناش المقترحة.",
    "No provider available",
    "No provider answered the rescue call. Try one of the suggested tow numbers.",
  ],
  [
    "sos_cancelled",
    "أُلغي طلب النجدة",
    "ألغى العميل طلب النجدة.",
    "Rescue request cancelled",
    "The owner cancelled the rescue request.",
  ],
  [
    "sos_provider_withdrew",
    "انسحب المزوّد",
    "اعتذر المزوّد عن طلب النجدة. جرّب مزوّداً آخر أو اتصل بالأرقام المقترحة.",
    "Provider withdrew",
    "The provider withdrew from the rescue request. Try another provider or call one of the suggested numbers.",
  ],
  [
    "some_unknown_type",
    "إشعار جديد",
    "يوجد تحديث جديد لتطبيق محور",
    "New notification",
    "There is a new update for Mahwar",
  ],
];

test("simple types render in both languages", () => {
  for (const [type, arTitle, arBody, enTitle, enBody] of simpleCases) {
    assert.deepEqual(buildTitleBody(type, {}, "ar"), { title: arTitle, body: arBody }, `ar ${type}`);
    assert.deepEqual(buildTitleBody(type, {}, "en"), { title: enTitle, body: enBody }, `en ${type}`);
  }
});

// Regression: the exact ORIGINAL Arabic output (live send-push-notification v25
// buildTitleBody), for EVERY type — including the no-service-name and
// no-provider cases — so any future drift in the Arabic strings fails a test.
// [type, metadata, expectedTitle, expectedBody]
const originalArabicCases: Array<[string, Record<string, unknown>, string, string]> = [
  ["new_order", {}, "طلب جديد", "لديك طلب جديد"],
  ["new_order", { service_name: "كهرباء" }, "طلب جديد", "لديك طلب جديد: كهرباء"],
  ["price_offer", {}, "عرض سعر جديد", "تم استلام عرض سعر جديد"],
  ["price_offer", { provider_name: "أحمد", price: 150 }, "عرض سعر جديد", "أحمد قدم عرض سعر 150 ج.م"],
  [
    "price_offer",
    { provider_name: "أحمد", price: 150, service_name: "كهرباء" },
    "عرض سعر جديد",
    "أحمد قدم عرض سعر 150 ج.م لطلب كهرباء",
  ],
  ["order_confirmed", {}, "تم تأكيد الطلب", "وافق العميل على عرضك — يمكنك بدء التنفيذ"],
  ["order_rejected", {}, "تم رفض الطلب", "تم رفض الطلب"],
  ["order_rejected", { provider_name: "خالد" }, "تم رفض الطلب", "تم رفض الطلب من خالد"],
  ["order_rejected", { by: "owner" }, "تم رفض عرضك", "رفض العميل عرضك"],
  ["order_cancelled", {}, "تم إلغاء الطلب", "تم إلغاء هذا الطلب"],
  ["order_cancelled", { by: "owner" }, "تم إلغاء الطلب", "قام العميل بإلغاء الطلب"],
  ["order_completed", {}, "تم إتمام الطلب", "تم إتمام خدمة الطلب بنجاح"],
  ["shift_started", {}, "بدء ساعات العمل", "بدأت ساعات عملك — أنت الآن متاح أمام العملاء"],
  ["shift_ended", {}, "انتهاء ساعات العمل", "انتهت ساعات عملك — أصبحت الآن غير متاح"],
  ["rating_received", {}, "تقييم جديد", "حصلت على تقييم جديد"],
  ["rating_received", { rating: 4 }, "تقييم جديد", "حصلت على تقييم 4 من 5"],
  ["new_message", {}, "رسالة جديدة", "وصلتك رسالة جديدة"],
  ["broadcast", {}, "إشعار", ""],
  ["broadcast", { title: "عرض", body: "خصم" }, "عرض", "خصم"],
  ["some_unknown_type", {}, "إشعار جديد", "يوجد تحديث جديد لتطبيق محور"],
];

test("arabic output matches the original implementation exactly", () => {
  for (const [type, metadata, title, body] of originalArabicCases) {
    assert.deepEqual(
      buildTitleBody(type, metadata, "ar"),
      { title, body },
      `ar ${type} ${JSON.stringify(metadata)}`,
    );
  }
});

test("new_order uses service name, with the full fallback chain", () => {
  const dbFirst = buildTitleBody(
    "new_order",
    { service_name: "سباكة" },
    "ar",
    "كهرباء",
  );
  assert.deepEqual(dbFirst, { title: "طلب جديد", body: "لديك طلب جديد: كهرباء" });

  const metaOnly = buildTitleBody("new_order", { service_name: "سباكة" }, "ar");
  assert.deepEqual(metaOnly, { title: "طلب جديد", body: "لديك طلب جديد: سباكة" });

  const noServiceAr = buildTitleBody("new_order", {}, "ar");
  assert.deepEqual(noServiceAr, { title: "طلب جديد", body: "لديك طلب جديد" });

  const noServiceEn = buildTitleBody("new_order", {}, "en");
  assert.deepEqual(noServiceEn, { title: "New order", body: "You have a new order" });

  const enWithDb = buildTitleBody("new_order", {}, "en", "Electricity");
  assert.deepEqual(enWithDb, { title: "New order", body: "You have a new order: Electricity" });
});

test("price_offer with provider + price + service, in both languages", () => {
  const meta = { provider_name: "أحمد", price: 150, service_name: "كهرباء" };
  assert.deepEqual(buildTitleBody("price_offer", meta, "ar"), {
    title: "عرض سعر جديد",
    body: "أحمد قدم عرض سعر 150 ج.م لطلب كهرباء",
  });
  assert.deepEqual(buildTitleBody("price_offer", meta, "en"), {
    title: "New price offer",
    body: "أحمد offered a price of 150 EGP for كهرباء",
  });
});

test("price_offer price 0 is still an offer", () => {
  const meta = { provider_name: "أحمد", price: 0, service_name: "كهرباء" };
  assert.equal(buildTitleBody("price_offer", meta, "ar").body, "أحمد قدم عرض سعر 0 ج.م لطلب كهرباء");
});

test("price_offer without provider falls back to the generic line", () => {
  assert.deepEqual(buildTitleBody("price_offer", { price: 100 }, "ar"), {
    title: "عرض سعر جديد",
    body: "تم استلام عرض سعر جديد",
  });
  assert.deepEqual(buildTitleBody("price_offer", { price: 100 }, "en"), {
    title: "New price offer",
    body: "A new price offer was received",
  });
});

test("price_offer without a service name omits the service suffix", () => {
  const meta = { provider_name: "أحمد", price: 100 };
  assert.equal(buildTitleBody("price_offer", meta, "ar").body, "أحمد قدم عرض سعر 100 ج.م");
  assert.equal(buildTitleBody("price_offer", meta, "en").body, "أحمد offered a price of 100 EGP");
});

test("order_rejected with and without provider", () => {
  assert.deepEqual(buildTitleBody("order_rejected", { provider_name: "خالد" }, "ar"), {
    title: "تم رفض الطلب",
    body: "تم رفض الطلب من خالد",
  });
  assert.deepEqual(buildTitleBody("order_rejected", { provider_name: "خالد" }, "en"), {
    title: "Order rejected",
    body: "The order was rejected by خالد",
  });
  assert.deepEqual(buildTitleBody("order_rejected", {}, "ar"), {
    title: "تم رفض الطلب",
    body: "تم رفض الطلب",
  });
  assert.deepEqual(buildTitleBody("order_rejected", {}, "en"), {
    title: "Order rejected",
    body: "The order was rejected",
  });
});

test("owner-caused transitions read as customer messages for the provider", () => {
  assert.deepEqual(buildTitleBody("order_rejected", { by: "owner" }, "en"), {
    title: "Your offer was rejected",
    body: "The customer rejected your offer",
  });
  assert.deepEqual(buildTitleBody("order_cancelled", { by: "owner" }, "en"), {
    title: "Order cancelled",
    body: "The customer cancelled the order",
  });
  // by=provider / by=timeout must keep the owner-facing wording.
  assert.equal(buildTitleBody("order_rejected", { by: "provider" }, "ar").title, "تم رفض الطلب");
  assert.equal(buildTitleBody("order_cancelled", { by: "timeout" }, "ar").body, "تم إلغاء هذا الطلب");
});

test("movement states render in both languages", () => {
  assert.deepEqual(buildTitleBody("order_provider_stationary", { minutes: 12 }, "ar"), {
    title: "المزوّد واقف في مكانه",
    body: "موقع المزوّد مش بيتحرك من 12 دقيقة. تقدر تتصل بيه تطمن أو تستنى شوية.",
  });
  assert.deepEqual(buildTitleBody("order_provider_stationary", { minutes: 12 }, "en"), {
    title: "The provider has stopped",
    body:
      "The provider's location has not moved for 12 minutes. You can call them or wait a little longer.",
  });

  assert.deepEqual(buildTitleBody("order_provider_wandering", {}, "ar"), {
    title: "المزوّد مش بيقرب منك",
    body:
      "المزوّد بيتحرك لكنه مش بيقرب من موقعك. تقدر تتصل بيه أو تلغي الطلب وتختار مزوّد تاني.",
  });
  assert.deepEqual(buildTitleBody("order_provider_wandering", {}, "en"), {
    title: "The provider is not getting closer",
    body:
      "The provider is moving but not towards your location. Call them, or cancel the order and choose another provider.",
  });

  assert.deepEqual(buildTitleBody("order_stationary_reminder", { minutes: 9 }, "ar"), {
    title: "العميل مستني — لسه واقف في مكانك؟",
    body: "موقعك مش بيتحرك من 9 دقيقة والطلب لسه شغال. حرّك العربية أو اتصل بالعميل تطمنه.",
  });
  assert.deepEqual(buildTitleBody("order_stationary_reminder", { minutes: 9 }, "en"), {
    title: "The customer is waiting — still parked?",
    body:
      "Your location has not moved for 9 minutes and the order is still active. Start moving or call the customer.",
  });

  assert.deepEqual(buildTitleBody("order_route_reminder", {}, "ar"), {
    title: "تأكد إنك رايح للعميل",
    body: "تحركك مش بيقرّبك من موقع العميل. راجع الاتجاه قبل ما المشوار يطول.",
  });
  assert.deepEqual(buildTitleBody("order_route_reminder", {}, "en"), {
    title: "Check your route to the customer",
    body:
      "Your movement is not getting you closer to the customer. Check the route before the trip takes longer.",
  });
});

test("rating_received with and without value (including 0)", () => {
  assert.deepEqual(buildTitleBody("rating_received", { rating: 4 }, "ar"), {
    title: "تقييم جديد",
    body: "حصلت على تقييم 4 من 5",
  });
  assert.deepEqual(buildTitleBody("rating_received", { rating: 4 }, "en"), {
    title: "New rating",
    body: "You received a rating of 4 out of 5",
  });
  assert.equal(buildTitleBody("rating_received", { rating: 0 }, "ar").body, "حصلت على تقييم 0 من 5");
  assert.deepEqual(buildTitleBody("rating_received", {}, "ar"), {
    title: "تقييم جديد",
    body: "حصلت على تقييم جديد",
  });
  assert.deepEqual(buildTitleBody("rating_received", {}, "en"), {
    title: "New rating",
    body: "You received a new rating",
  });
});

test("price revision types render the amounts in both languages", () => {
  assert.deepEqual(
    buildTitleBody("price_change_request", { old_price: 200, new_price: 350 }, "ar"),
    {
      title: "طلب تعديل السعر",
      body: "المزوّد طلب تعديل السعر من 200 ج.م إلى 350 ج.م. راجع السبب وقرّر خلال 10 دقائق.",
    },
  );
  assert.deepEqual(
    buildTitleBody("price_change_request", { old_price: 200, new_price: 350 }, "en"),
    {
      title: "Price change request",
      body:
        "The provider asked to change the price from 200 EGP to 350 EGP. Review the reason and decide within 10 minutes.",
    },
  );

  assert.deepEqual(buildTitleBody("price_change_approved", { new_price: 350 }, "ar"), {
    title: "تمت الموافقة على تعديل السعر",
    body: "وافق العميل على السعر الجديد 350 ج.م — أكمل التنفيذ",
  });
  assert.deepEqual(buildTitleBody("price_change_approved", { new_price: 350 }, "en"), {
    title: "Price change approved",
    body: "The customer approved the new price of 350 EGP — continue the job",
  });

  assert.deepEqual(buildTitleBody("price_change_rejected", { new_price: 350 }, "ar"), {
    title: "تم رفض تعديل السعر",
    body: "رفض العميل السعر الجديد 350 ج.م. اختر: أكمل بالسعر الأصلي أو انسحب.",
  });
  assert.deepEqual(buildTitleBody("price_change_rejected", { new_price: 350 }, "en"), {
    title: "Price change rejected",
    body:
      "The customer rejected the new price of 350 EGP. Choose: continue at the original price or withdraw.",
  });

  assert.deepEqual(buildTitleBody("price_change_continued", { price: 200 }, "ar"), {
    title: "المزوّد سيكمل العمل",
    body: "أبلغ المزوّد أنه سيكمل بالسعر الأصلي 200 ج.م",
  });
  assert.deepEqual(buildTitleBody("price_change_continued", { price: 200 }, "en"), {
    title: "Provider will continue",
    body: "The provider confirmed they will continue at the original price of 200 EGP",
  });
});

test("support_reply: subject in both languages, no-subject fallback", () => {
  assert.deepEqual(buildTitleBody("support_reply", { subject: "مشكلة في الطلب" }, "ar"), {
    title: "رد على تذكرتك",
    body: "ردّت الإدارة على تذكرتك «مشكلة في الطلب». اضغط لعرض الرد.",
  });
  assert.deepEqual(buildTitleBody("support_reply", { subject: "Order issue" }, "en"), {
    title: "Reply to your ticket",
    body: "The team replied to your ticket “Order issue”. Tap to see the reply.",
  });
  assert.deepEqual(buildTitleBody("support_reply", {}, "ar"), {
    title: "رد على تذكرتك",
    body: "ردّت الإدارة على تذكرتك. اضغط لعرض الرد.",
  });
  assert.deepEqual(buildTitleBody("support_reply", {}, "en"), {
    title: "Reply to your ticket",
    body: "The team replied to your ticket. Tap to see the reply.",
  });
});

test("new_device_login: bilingual, platform metadata does not leak", () => {
  assert.deepEqual(buildTitleBody("new_device_login", { platform: "android" }, "ar"), {
    title: "دخول من جهاز جديد",
    body: "تم تسجيل الدخول إلى حسابك من جهاز جديد. الطلبات تُدار من الجهاز الذي أنشأها.",
  });
  assert.deepEqual(buildTitleBody("new_device_login", { platform: "ios" }, "en"), {
    title: "New device sign-in",
    body:
      "Your account was signed in from a new device. Orders are managed from the device that created them.",
  });
});

test("provider_verified: bilingual congratulations", () => {
  assert.deepEqual(buildTitleBody("provider_verified", { deep_link: "home" }, "ar"), {
    title: "مبروك — ورشتك بقت موثّقة في محور",
    body:
      "حصلت على علامة التوثيق وعضوية محور من أول يوم — أنت دلوقتي مزوّد موثّق وعضو مؤسس، وأي طلب قريب منك هيوصلّك على طول. يارب دايماً في الشغل.",
  });
  assert.deepEqual(buildTitleBody("provider_verified", { deep_link: "home" }, "en"), {
    title: "Congrats — your workshop is verified on Mahwar",
    body:
      "You've earned the verification badge and Mahwar founding membership — you're now a verified provider and a founding member, and nearby orders will reach you right away.",
  });
});

test("broadcast: arabic uses title/body", () => {
  assert.deepEqual(buildTitleBody("broadcast", { title: "عرض", body: "خصم 20%" }, "ar"), {
    title: "عرض",
    body: "خصم 20%",
  });
});

test("broadcast: english prefers *_en, else falls back to arabic", () => {
  assert.deepEqual(
    buildTitleBody("broadcast", { title: "عرض", body: "خصم", title_en: "Offer", body_en: "Discount" }, "en"),
    { title: "Offer", body: "Discount" },
  );
  assert.deepEqual(buildTitleBody("broadcast", { title: "عرض", body: "خصم" }, "en"), {
    title: "عرض",
    body: "خصم",
  });
});

test("broadcast: empty metadata falls back to defaults", () => {
  assert.deepEqual(buildTitleBody("broadcast", {}, "ar"), { title: "إشعار", body: "" });
  assert.deepEqual(buildTitleBody("broadcast", {}, "en"), { title: "Notification", body: "" });
});

test("resolveServiceName fallback chain", () => {
  assert.equal(resolveServiceName({ service_name: "ب" }, "أ"), "أ");
  assert.equal(resolveServiceName({ service_name: "ب" }, null), "ب");
  assert.equal(resolveServiceName({}), undefined);
  assert.equal(resolveServiceName({ service_name: "   " }, ""), undefined);
  assert.equal(resolveServiceName({ service_name: "   " }), undefined);
});

test("normalizeLanguage defaults unknown values to arabic", () => {
  assert.equal(normalizeLanguage("en"), "en");
  assert.equal(normalizeLanguage("ar"), "ar");
  assert.equal(normalizeLanguage(undefined), "ar");
  assert.equal(normalizeLanguage(null), "ar");
  assert.equal(normalizeLanguage("EN"), "ar");
  assert.equal(normalizeLanguage("fr"), "ar");
});

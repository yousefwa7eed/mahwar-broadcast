// Bilingual (Arabic / English) text for push notifications.
//
// Extracted out of index.ts so it can be unit-tested without any Deno-only API
// (this module has zero imports and no runtime side effects).
//
// ── Keep in sync with the Flutter side ────────────────────────────────────────
// The SAME in-app notifications are rendered client-side from ARB strings.
// Flutter counterpart:
//   lib/l10n/app_ar.arb + lib/l10n/app_en.arb
//   rendered by lib/core/models/notification_model.dart
//   (that file carries the reverse comment pointing back here).
//
// Edge branch → Flutter ARB key:
//   new_order       title → notificationTitleNewOrder
//                   body  → notificationBodyNewOrderWithService / notificationBodyNewOrder
//   price_offer     title → notificationTitlePriceOffer
//                   body  → notificationBodyPriceOfferWithService / notificationBodyPriceOffer
//                           / notificationBodyPriceOfferReceived
//   order_confirmed title → notificationTitleOrderConfirmed
//                   body  → notificationBodyOrderConfirmedForProvider
//   order_rejected  title → notificationTitleOrderRejected | notificationTitleOrderRejectedForProvider
//                   body  → notificationBodyOrderRejectedWithProvider / notificationBodyOrderRejected
//                           / notificationBodyOrderRejectedForProvider (metadata.by = "owner")
//   order_cancelled title → notificationTitleOrderCancelled
//                   body  → notificationBodyOrderCancelled
//                           / notificationBodyOrderCancelledForProvider (metadata.by = "owner")
//                           / metadata.admin_note as-is (metadata.by = "admin" — إلغاء إداري بسببه)
//   order_completed title → notificationTitleOrderCompleted
//                   body  → notificationBodyOrderCompleted
//   order_completion_request  title → notificationTitleCompletionRequest
//                   body  → notificationBodyCompletionRequest
//   order_completion_reminder title → notificationTitleCompletionReminder
//                   body  → notificationBodyCompletionReminder
//   shift_started   title → notificationTitleShiftStarted
//                   body  → notificationBodyShiftStarted
//   shift_ended     title → notificationTitleShiftEnded
//                   body  → notificationBodyShiftEnded
//   rating_received title → notificationTitleRatingReceived
//                   body  → notificationBodyRatingWithValue / notificationBodyRating
//   new_message     title → notificationTitleNewMessage
//                   body  → notificationBodyNewMessage
//   price_change_request   title → notificationTitlePriceChangeRequest
//                   body  → notificationBodyPriceChangeRequest (metadata.old_price/new_price)
//   price_change_approved  title → notificationTitlePriceChangeApproved
//                   body  → notificationBodyPriceChangeApproved (metadata.new_price)
//   price_change_rejected  title → notificationTitlePriceChangeRejected
//                   body  → notificationBodyPriceChangeRejected (metadata.new_price)
//   price_change_continued title → notificationTitlePriceChangeContinued
//                   body  → notificationBodyPriceChangeContinued (metadata.price)
//   price_change_expired   title → notificationTitlePriceChangeExpired
//                   body  → notificationBodyPriceChangeExpired (same text for both sides)
//   order_withdrawn_after_inspection title → notificationTitleOrderWithdrawnAfterInspection
//                   body  → notificationBodyOrderWithdrawnAfterInspection
//   order_location_required title → notificationTitleOrderLocationRequired
//                   body  → notificationBodyOrderLocationRequired
//   order_cancel_pending    title → notificationTitleOrderCancelPending
//                   body  → notificationBodyOrderCancelPending
//   order_provider_stationary title → notificationTitleOrderProviderStationary
//                   body  → notificationBodyOrderProviderStationary (metadata.minutes)
//   order_provider_wandering title → notificationTitleOrderProviderWandering
//                   body  → notificationBodyOrderProviderWandering
//   order_stationary_reminder title → notificationTitleOrderStationaryReminder
//                   body  → notificationBodyOrderStationaryReminder (metadata.minutes)
//   order_route_reminder title → notificationTitleOrderRouteReminder
//                   body  → notificationBodyOrderRouteReminder
//   sos_request     title → notificationTitleSosRequest
//                   body  → notificationBodySosRequest
//   sos_accepted    title → notificationTitleSosAccepted
//                   body  → notificationBodySosAccepted
//   sos_failed      title → notificationTitleSosFailed
//                   body  → notificationBodySosFailed
//   sos_cancelled   title → notificationTitleSosCancelled
//                   body  → notificationBodySosCancelled
//   sos_provider_withdrew title → notificationTitleSosProviderWithdrew
//                   body  → notificationBodySosProviderWithdrew
//   account_warning title → notificationTitleAccountWarning
//                   body  → notificationBodyAccountWarning, or metadata.note
//                           (the admin's own wording) when present
//   report_reviewed title → notificationTitleReportReviewed
//                   body  → notificationBodyReportReviewedConfirmed
//                           / notificationBodyReportReviewedDismissed (metadata.decision)
//   support_reply   title → notificationTitleSupportReply
//                   body  → notificationBodySupportReply (metadata.subject)
//                           / notificationBodySupportReplyNoSubject
//   join_request    title → notificationTitleJoinRequest
//                   body  → notificationBodyJoinRequest (metadata.driver_name)
//                           / notificationBodyJoinRequestGeneric
//   order_offer     title → notificationTitleOrderOffer
//                   body  → notificationBodyOrderOfferWithService / notificationBodyOrderOffer
//   offer_rejected  title → notificationTitleOfferRejected
//                   body  → notificationBodyOfferRejectedWithDriver / notificationBodyOfferRejected
//   offer_expired   title → notificationTitleOfferExpired
//                   body  → notificationBodyOfferExpiredWithUnit / notificationBodyOfferExpired
//   offer_exhausted title → notificationTitleOfferExhausted
//                   body  → notificationBodyOfferExhaustedWithService / notificationBodyOfferExhausted
//   join_approved   title → notificationTitleJoinApproved
//                   body  → notificationBodyJoinApproved (metadata.workshop_name/unit_label)
//                           / notificationBodyJoinApprovedGeneric
//   join_rejected   title → notificationTitleJoinRejected
//                   body  → notificationBodyJoinRejected (metadata.workshop_name)
//                           / notificationBodyJoinRejectedGeneric
//   unit_assigned   title → notificationTitleUnitAssigned
//                   body  → notificationBodyUnitAssigned (metadata.workshop_name)
//                           / notificationBodyUnitAssignedGeneric
//   removed_from_org title → notificationTitleRemovedFromOrg
//                   body  → notificationBodyRemovedFromOrg (metadata.workshop_name)
//                           / notificationBodyRemovedFromOrgGeneric
//   driver_left     title → notificationTitleDriverLeft
//                   body  → notificationBodyDriverLeft (metadata.driver_name)
//                           / notificationBodyDriverLeftGeneric
//   new_device_login title → notificationTitleNewDeviceLogin
//                   body  → notificationBodyNewDeviceLogin (metadata.platform, unused in text)
//   provider_verified title → notificationTitleProviderVerified
//                   body  → notificationBodyProviderVerified (metadata.deep_link = home)
//   broadcast       title → metadata.title_en (en) / metadata.title, fallback "Notification"/"إشعار"
//                   body  → metadata.body_en (en) / metadata.body
//   default         title → notificationTitleDefault
//                   body  → notificationBodyDefault
//   currency → egp  ("ج.م" in ar / "EGP" in en)
//   no resolvable service name → the service suffix is omitted (as before)

export type NotificationLanguage = "ar" | "en";

export function normalizeLanguage(value: unknown): NotificationLanguage {
  return value === "en" ? "en" : "ar";
}

function nonEmptyString(value: unknown): string | undefined {
  return typeof value === "string" && value.trim() ? value : undefined;
}

const CURRENCY: Record<NotificationLanguage, string> = {
  ar: "ج.م",
  en: "EGP",
};

/**
 * Resolve the service label shown in a notification body.
 * Priority: name from service_types (by metadata.service_type_id, in the
 * requested language, supplied by the caller as `serviceNameFromDb`)
 * → metadata.service_name → undefined. When undefined the callers omit the
 * service suffix, exactly like the original Arabic-only implementation.
 */
export function resolveServiceName(
  metadata: Record<string, unknown>,
  serviceNameFromDb?: string | null,
): string | undefined {
  return nonEmptyString(serviceNameFromDb) ?? nonEmptyString(metadata["service_name"]);
}

/**
 * Build the push title/body for a notification in the recipient's language.
 *
 * @param type            notifications.type
 * @param metadata        notifications.metadata (jsonb)
 * @param language        recipient language ("ar" | "en"); anything else → "ar"
 * @param serviceNameFromDb  service_types.name_ar|name_en for metadata.service_type_id
 */
export function buildTitleBody(
  type: string,
  metadata: Record<string, unknown>,
  language: unknown = "ar",
  serviceNameFromDb?: string | null,
): { title: string; body: string } {
  const lang = normalizeLanguage(language);
  const en = lang === "en";
  const serviceName = resolveServiceName(metadata, serviceNameFromDb);
  const providerName = nonEmptyString(metadata["provider_name"]);
  // actor who caused the transition — only `by: "owner"` notifications are
  // addressed to the provider (see the SQL RPCs that insert them).
  const by = nonEmptyString(metadata["by"]);
  const price = metadata["price"];
  const rating = metadata["rating"];
  const currency = CURRENCY[lang];

  switch (type) {
    case "new_order":
      return {
        title: en ? "New order" : "طلب جديد",
        body: serviceName
          ? (en ? `You have a new order: ${serviceName}` : `لديك طلب جديد: ${serviceName}`)
          : (en ? "You have a new order" : "لديك طلب جديد"),
      };
    case "price_offer": {
      const title = en ? "New price offer" : "عرض سعر جديد";
      if (providerName && price != null) {
        return {
          title,
          body: en
            ? `${providerName} offered a price of ${price} ${currency}${serviceName ? ` for ${serviceName}` : ""}`
            : `${providerName} قدم عرض سعر ${price} ${currency}${serviceName ? ` لطلب ${serviceName}` : ""}`,
        };
      }
      return {
        title,
        body: en ? "A new price offer was received" : "تم استلام عرض سعر جديد",
      };
    }
    case "order_confirmed":
      // Owner accepted the provider's price — this notification only ever
      // targets the provider, so it must not read like an owner-facing message.
      return {
        title: en ? "Order confirmed" : "تم تأكيد الطلب",
        body: en
          ? "The customer accepted your offer — you can start the job"
          : "وافق العميل على عرضك — يمكنك بدء التنفيذ",
      };
    case "order_rejected":
      if (by === "owner") {
        return {
          title: en ? "Your offer was rejected" : "تم رفض عرضك",
          body: en ? "The customer rejected your offer" : "رفض العميل عرضك",
        };
      }
      return {
        title: en ? "Order rejected" : "تم رفض الطلب",
        body: providerName
          ? (en ? `The order was rejected by ${providerName}` : `تم رفض الطلب من ${providerName}`)
          : (en ? "The order was rejected" : "تم رفض الطلب"),
      };
    case "order_cancelled":
      return {
        title: en ? "Order cancelled" : "تم إلغاء الطلب",
        body: by === "admin"
          // إلغاء إداري من لوحة التحكم: النص = سبب الإدارة نفسه.
          ? (nonEmptyString(metadata["admin_note"]) ??
            (en ? "This order was cancelled" : "تم إلغاء هذا الطلب"))
          : by === "owner"
          ? (en ? "The customer cancelled the order" : "قام العميل بإلغاء الطلب")
          : (en ? "This order was cancelled" : "تم إلغاء هذا الطلب"),
      };
    case "order_completed":
      return {
        title: en ? "Order completed" : "تم إتمام الطلب",
        body: en ? "The order service was completed successfully" : "تم إتمام خدمة الطلب بنجاح",
      };
    // إغلاق بمشاركة الطرفين: المزوّد ضغط «أتممت» والإغلاق في يد العميل.
    case "order_completion_request":
      return {
        title: en ? "Confirm order closure" : "أكّد إغلاق الطلب",
        body: en
          ? "The provider says the service is done. Confirm the closure, or report a problem — the order stays pending until you respond."
          : "المزوّد أكّد إنه خلّص الخدمة. أكّد الإغلاق، أو بلّغ لو فيه مشكلة — الطلب معلّق لحد ردّك.",
      };
    case "order_completion_reminder":
      return {
        title: en ? "Your order is still pending" : "طلبك لسه معلّق",
        body: en
          ? "Please confirm the closure of your order — you can't request a new service until it's closed."
          : "من فضلك أكّد إغلاق طلبك — مش هتقدر تطلب خدمة جديدة غير لما يتقفل.",
      };
    case "shift_started":
      return {
        title: en ? "Work hours started" : "بدء ساعات العمل",
        body: en
          ? "Your working hours have started — you are now available to customers"
          : "بدأت ساعات عملك — أنت الآن متاح أمام العملاء",
      };
    case "shift_ended":
      return {
        title: en ? "Work hours ended" : "انتهاء ساعات العمل",
        body: en
          ? "Your working hours have ended — you are now unavailable"
          : "انتهت ساعات عملك — أصبحت الآن غير متاح",
      };
    case "rating_received":
      return {
        title: en ? "New rating" : "تقييم جديد",
        body: rating != null
          ? (en ? `You received a rating of ${rating} out of 5` : `حصلت على تقييم ${rating} من 5`)
          : (en ? "You received a new rating" : "حصلت على تقييم جديد"),
      };
    case "new_message":
      return {
        title: en ? "New message" : "رسالة جديدة",
        body: en ? "You received a new message" : "وصلتك رسالة جديدة",
      };
    // تعديل السعر بعد الكشف: كل النصوص أدناه تُطابق مفاتيح ARB في تطبيق Flutter
    // حرفًا بحرف (نفس صيغة الطلب والرفض والانتهاء).
    case "price_change_request": {
      const oldPrice = metadata["old_price"];
      const newPrice = metadata["new_price"];
      return {
        title: en ? "Price change request" : "طلب تعديل السعر",
        body: en
          ? `The provider asked to change the price from ${oldPrice} ${currency} to ${newPrice} ${currency}. Review the reason and decide within 10 minutes.`
          : `المزوّد طلب تعديل السعر من ${oldPrice} ${currency} إلى ${newPrice} ${currency}. راجع السبب وقرّر خلال 10 دقائق.`,
      };
    }
    case "price_change_approved": {
      const newPrice = metadata["new_price"];
      return {
        title: en ? "Price change approved" : "تمت الموافقة على تعديل السعر",
        body: en
          ? `The customer approved the new price of ${newPrice} ${currency} — continue the job`
          : `وافق العميل على السعر الجديد ${newPrice} ${currency} — أكمل التنفيذ`,
      };
    }
    case "price_change_rejected": {
      const newPrice = metadata["new_price"];
      return {
        title: en ? "Price change rejected" : "تم رفض تعديل السعر",
        body: en
          ? `The customer rejected the new price of ${newPrice} ${currency}. Choose: continue at the original price or withdraw.`
          : `رفض العميل السعر الجديد ${newPrice} ${currency}. اختر: أكمل بالسعر الأصلي أو انسحب.`,
      };
    }
    case "price_change_continued":
      return {
        title: en ? "Provider will continue" : "المزوّد سيكمل العمل",
        body: en
          ? `The provider confirmed they will continue at the original price of ${price} ${currency}`
          : `أبلغ المزوّد أنه سيكمل بالسعر الأصلي ${price} ${currency}`,
      };
    case "price_change_expired":
      return {
        title: en ? "Price change expired" : "انتهت مهلة تعديل السعر",
        body: en
          ? "The response window for the price change expired — the provider can continue at the original price or withdraw."
          : "انتهت مهلة الرد على طلب تعديل السعر — يمكن للمزوّد الإكمال بالسعر الأصلي أو الانسحاب.",
      };
    case "order_withdrawn_after_inspection":
      return {
        title: en ? "Provider withdrew" : "اعتذر المزوّد عن الطلب",
        body: en
          ? "The provider withdrew after inspecting the problem. You can choose another provider to complete the order."
          : "انسحب المزوّد بعد الكشف على المشكلة. يمكنك اختيار مزوّد آخر لإكمال الطلب.",
      };
    // مراقب الصمت: الطلب مؤكد ولم يصل موقع المزوّد (5 دقائق)، ثم إنذار قبل
    // إلغاء العميل (15 دقيقة). النصان موجّهان للمزوّد وحده.
    case "order_location_required":
      return {
        title: en ? "Your order needs your location" : "طلبك يحتاج موقعك",
        body: en
          ? "The order is confirmed but we have no location from you — open the app and turn on location to complete it."
          : "الطلب مؤكد ولم يصلنا موقعك — افتح التطبيق وفعّل خدمة الموقع لإكمال الطلب.",
      };
    case "order_cancel_pending":
      return {
        title: en ? "The customer is about to cancel" : "العميل على وشك إلغاء الطلب",
        body: en
          ? "We have not received a location update from you for 15 minutes. Open the app now before the customer cancels."
          : "لم يصلنا تحديث لموقعك منذ 15 دقيقة. افتح التطبيق الآن قبل أن يلغي العميل الطلب.",
      };
    // تحليل حركة المزوّد: الحالة تُحسب في كرون الخادم، والنص يخبر ولا يحكم.
    case "order_provider_stationary": {
      const minutes = metadata["minutes"] ?? 0;
      return {
        title: en ? "The provider has stopped" : "المزوّد واقف في مكانه",
        body: en
          ? `The provider's location has not moved for ${minutes} minutes. You can call them or wait a little longer.`
          : `موقع المزوّد مش بيتحرك من ${minutes} دقيقة. تقدر تتصل بيه تطمن أو تستنى شوية.`,
      };
    }
    case "order_provider_wandering":
      return {
        title: en ? "The provider is not getting closer" : "المزوّد مش بيقرب منك",
        body: en
          ? "The provider is moving but not towards your location. Call them, or cancel the order and choose another provider."
          : "المزوّد بيتحرك لكنه مش بيقرب من موقعك. تقدر تتصل بيه أو تلغي الطلب وتختار مزوّد تاني.",
      };
    case "order_stationary_reminder": {
      const minutes = metadata["minutes"] ?? 0;
      return {
        title: en ? "The customer is waiting — still parked?" : "العميل مستني — لسه واقف في مكانك؟",
        body: en
          ? `Your location has not moved for ${minutes} minutes and the order is still active. Start moving or call the customer.`
          : `موقعك مش بيتحرك من ${minutes} دقيقة والطلب لسه شغال. حرّك العربية أو اتصل بالعميل تطمنه.`,
      };
    }
    case "order_route_reminder":
      return {
        title: en ? "Check your route to the customer" : "تأكد إنك رايح للعميل",
        body: en
          ? "Your movement is not getting you closer to the customer. Check the route before the trip takes longer."
          : "تحركك مش بيقرّبك من موقع العميل. راجع الاتجاه قبل ما المشوار يطول.",
      };
    // نجدة فورية (كل خدمات الطوارئ): النصوص تطابق مفاتيح ARB حرفاً بحرف.
    // نداء النجدة يجب أن يُقرأ كطارئ فوراً: الفعل في أول سطر بلا سعر.
    case "sos_request": {
      const service =
        (metadata["service_name"] as string | undefined)?.trim() ||
        (en ? "a tow truck" : "ونش");
      return {
        title: en ? "Instant rescue call" : "نداء نجدة فوري",
        body: en
          ? `A nearby owner needs ${service} now. Accept or decline immediately.`
          : `عميل قريب يحتاج ${service} الآن. اقبل أو ارفض فوراً.`,
      };
    }
    case "sos_accepted":
      return {
        title: en ? "A provider is on the way" : "مزوّد في طريقك",
        body: en
          ? "Your rescue request was accepted. The provider will call you."
          : "تم قبول طلب النجدة، سيتصل بك المزوّد.",
      };
    case "sos_failed":
      return {
        title: en ? "No provider available" : "لا يوجد مزوّد متاح",
        body: en
          ? "No provider answered the rescue call. Try the suggested numbers."
          : "لم يرد أي مزوّد على نداء النجدة. جرّب الأرقام المقترحة.",
      };
    case "sos_cancelled":
      return {
        title: en ? "Rescue request cancelled" : "أُلغي طلب النجدة",
        body: en
          ? "The owner cancelled the rescue request."
          : "ألغى العميل طلب النجدة.",
      };
    case "sos_provider_withdrew":
      return {
        title: en ? "Provider withdrew" : "انسحب المزوّد",
        body: en
          ? "The provider withdrew from the rescue request. Try another provider or call one of the suggested numbers."
          : "اعتذر المزوّد عن طلب النجدة. جرّب مزوّداً آخر أو اتصل بالأرقام المقترحة.",
      };
    // تحذير موثّق من الإدارة بعد تأكيد شكوى مرتبطة بطلب. نص الأدمن لو كتبه
    // هو الأدق، وإلا النص الافتراضي — ويجب أن يبقى مطابقًا لمفتاح ARB.
    case "account_warning":
      return {
        title: en ? "Warning from the Mahwar team" : "تحذير من إدارة محور",
        body: en
          ? (nonEmptyString(metadata["note"]) ??
            "You received a warning for violating the usage standards on one of your orders. Review the standards and comply; repeated violations may lead to a block.")
          : (nonEmptyString(metadata["note"]) ??
            "تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام في أحد طلباتك. راجع معايير الاستخدام والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب."),
      };
    case "report_reviewed": {
      const confirmed = metadata["decision"] === "confirmed";
      return {
        title: en ? "Your report was reviewed" : "تمت مراجعة بلاغك",
        body: en
          ? (confirmed
            ? "The team reviewed and confirmed your report and took the appropriate action. Thank you for helping keep Mahwar safe."
            : "The team reviewed your report and found no violation that requires action. Thank you for reaching out.")
          : (confirmed
            ? "راجعت الإدارة بلاغك وتأكدت منه، وتم اتخاذ الإجراء المناسب. شكرًا لمساعدتك في الحفاظ على محور."
            : "راجعت الإدارة بلاغك ولم يتأكد وجود مخالفة تستدعي إجراءً. شكرًا لتواصلك."),
      };
    }
    case "support_reply": {
      const subject = nonEmptyString(metadata["subject"]);
      return {
        title: en ? "Reply to your ticket" : "رد على تذكرتك",
        body: subject
          ? (en
            ? `The team replied to your ticket “${subject}”. Tap to see the reply.`
            : `ردّت الإدارة على تذكرتك «${subject}». اضغط لعرض الرد.`)
          : (en
            ? "The team replied to your ticket. Tap to see the reply."
            : "ردّت الإدارة على تذكرتك. اضغط لعرض الرد."),
      };
    }
    // دورة انضمام السواق للمؤسسة. الأسماء تأتي من metadata لكن النص
    // يجب أن يظل مفهوماً لو وصل ناقصاً، فلكل نوع نسخة عامة.
    case "join_request": {
      const driverName = nonEmptyString(metadata["driver_name"]);
      return {
        title: en ? "Driver join request" : "طلب انضمام سواق",
        body: driverName
          ? (en
            ? `${driverName} wants to join your organization`
            : `${driverName} يطلب الانضمام لمؤسستك`)
          : (en
            ? "A driver wants to join your organization"
            : "سواق يطلب الانضمام لمؤسستك"),
      };
    }
    case "join_approved": {
      const orgName = nonEmptyString(metadata["workshop_name"]);
      const unitLabel = nonEmptyString(metadata["unit_label"]);
      return {
        title: en ? "You joined the organization" : "تم قبول انضمامك",
        body: orgName && unitLabel
          ? (en
            ? `${orgName} approved your request — your vehicle is ${unitLabel}`
            : `وافقت ${orgName} على انضمامك — وحدتك: ${unitLabel}`)
          : (en
            ? "Your join request was approved — you are now part of the team"
            : "تمت الموافقة على طلب انضمامك — أصبحت ضمن الفريق"),
      };
    }
    case "join_rejected": {
      const orgName = nonEmptyString(metadata["workshop_name"]);
      return {
        title: en ? "Join request rejected" : "تم رفض طلب الانضمام",
        body: orgName
          ? (en
            ? `${orgName} rejected your join request`
            : `اعتذرت ${orgName} عن قبول طلب انضمامك`)
          : (en
            ? "Your join request was rejected"
            : "تم رفض طلب انضمامك"),
      };
    }
    case "unit_assigned": {
      const orgName = nonEmptyString(metadata["workshop_name"]);
      return {
        title: en ? "A vehicle was assigned to you" : "تم إسناد وحدة إليك",
        body: orgName
          ? (en
            ? `${orgName} added you to one of its vehicles`
            : `أضافتك ${orgName} إلى إحدى وحداتها`)
          : (en
            ? "You were added to one of the organization's vehicles"
            : "تمت إضافتك إلى إحدى وحدات المؤسسة"),
      };
    }
    case "removed_from_org": {
      const orgName = nonEmptyString(metadata["workshop_name"]);
      return {
        title: en ? "You were removed from the organization" : "تم إنهاء ارتباطك بالمؤسسة",
        body: orgName
          ? (en
            ? `${orgName} ended your association with its vehicles`
            : `أنهت ${orgName} ارتباطك بوحداتها`)
          : (en
            ? "Your association with the organization's vehicles has ended"
            : "تم إنهاء ارتباطك بوحدات المؤسسة"),
      };
    }
    case "driver_left": {
      const driverName = nonEmptyString(metadata["driver_name"]);
      return {
        title: en ? "A driver left your organization" : "انسحب سواق من مؤسستك",
        body: driverName
          ? (en
            ? `${driverName} left your organization`
            : `${driverName} انسحب من مؤسستك`)
          : (en
            ? "A driver left your organization"
            : "انسحب أحد سواقي مؤسستك"),
      };
    }
    // توزيع العروض: العرض يذهب للسواق في نافذة دقيقتين، والرفض/انتهاء المهلة/
    // نفاد الوحدات يذهب للمدير ليعيد الإسناد أو يرفض الطلب.
    case "order_offer": {
      const service = nonEmptyString(metadata["service_name"]);
      return {
        title: en ? "A new request awaits your reply" : "طلب جديد ينتظر ردّك",
        body: service
          ? (en
            ? `${service} request — you have two minutes to accept or decline.`
            : `طلب ${service} — عندك دقيقتين للقبول أو الرفض.`)
          : (en
            ? "You have a new request — two minutes to accept or decline."
            : "عندك طلب جديد — دقيقتين للقبول أو الرفض."),
      };
    }
    case "offer_rejected": {
      const driverName = nonEmptyString(metadata["driver_name"]);
      return {
        title: en ? "A driver declined the request" : "السواق رفض الطلب",
        body: driverName
          ? (en
            ? `${driverName} declined the offer — reassign it to another unit or decline it.`
            : `${driverName} رفض العرض — أعد إسناده لوحدة تانية أو ارفضه.`)
          : (en
            ? "A driver declined the offer — reassign it to another unit or decline it."
            : "رفض أحد السواقين العرض — أعد إسناده لوحدة تانية أو ارفضه."),
      };
    }
    case "offer_expired": {
      const unitLabel = nonEmptyString(metadata["unit_label"]);
      return {
        title: en ? "The offer window expired" : "انتهت مهلة عرض الطلب",
        body: unitLabel
          ? (en
            ? `${unitLabel} did not reply in time — reassign it to another unit.`
            : `${unitLabel} ما ردّتش في الوقت — أعد الإسناد لوحدة تانية.`)
          : (en
            ? "No reply within the offer window — reassign it to another unit."
            : "انتهت مهلة الرد على العرض — أعد الإسناد لوحدة تانية."),
      };
    }
    case "offer_exhausted": {
      const service = nonEmptyString(metadata["service_name"]);
      return {
        title: en ? "No unit took the request" : "مفيش وحدة استلمت الطلب",
        body: service
          ? (en
            ? `No available unit for the ${service} request — review your units or assign it manually.`
            : `مفيش وحدة متاحة لطلب ${service} — راجع الوحدات أو اسنده يدويًا.`)
          : (en
            ? "No available unit for the request — review your units or assign it manually."
            : "مفيش وحدة متاحة للطلب — راجع الوحدات أو اسنده يدويًا."),
      };
    }
    // أمان الحساب: تسجيل نفس الحساب على جهاز جديد. النص يطابق مفاتيح ARB
    // حرفاً بحرف ويذكر قاعدة الجهاز المالك للطلب قبل أن يصطدم بها المستخدم.
    case "new_device_login":
      return {
        title: en ? "New device sign-in" : "دخول من جهاز جديد",
        body: en
          ? "Your account was signed in from a new device. Orders are managed from the device that created them."
          : "تم تسجيل الدخول إلى حسابك من جهاز جديد. الطلبات تُدار من الجهاز الذي أنشأها.",
      };
    // تهنئة لمرة واحدة بعد اكتمال مدة التوثيق (يومان من تسجيل المزوّد):
    // التوثيق نفسه محسوب على العميل من created_at، فهذا الإشعار هو حدث الخادم
    // الوحيد الذي يُثبت لحظة «حصوله» ويُضمن ألا يتكرر.
    case "provider_verified":
      return {
        title: en
          ? "Congrats — your workshop is verified on Mahwar"
          : "مبروك — ورشتك بقت موثّقة في محور",
        body: en
          ? "You've earned the verification badge and Mahwar founding membership — you're now a verified provider and a founding member, and nearby orders will reach you right away."
          : "حصلت على علامة التوثيق وعضوية محور من أول يوم — أنت دلوقتي مزوّد موثّق وعضو مؤسس، وأي طلب قريب منك هيوصلّك على طول. يارب دايماً في الشغل.",
      };
    case "broadcast": {
      // إشعار عام: العنوان والنص يأتيان مباشرة من metadata (محددان من المالك).
      // English uses the *_en variants when present, else falls back to the Arabic ones.
      const title = en
        ? (nonEmptyString(metadata["title_en"]) ?? nonEmptyString(metadata["title"]))
        : nonEmptyString(metadata["title"]);
      const body = en
        ? (nonEmptyString(metadata["body_en"]) ?? nonEmptyString(metadata["body"]))
        : nonEmptyString(metadata["body"]);
      return {
        title: title ?? (en ? "Notification" : "إشعار"),
        body: body ?? "",
      };
    }
    default:
      return {
        title: en ? "New notification" : "إشعار جديد",
        body: en ? "There is a new update for Mahwar" : "يوجد تحديث جديد لتطبيق محور",
      };
  }
}

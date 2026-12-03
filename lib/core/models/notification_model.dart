import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
import '../constants/app_colors.dart';
import '../services/server_clock.dart';
import '../utils/link_opener.dart';
import '../utils/supabase_time.dart';

class NotificationModel {
  final String id;
  final String userId;
  final String? orderId;
  final String type;
  final Map<String, dynamic>? metadata;
  final bool isRead;
  final DateTime? createdAt;

  const NotificationModel({
    required this.id,
    required this.userId,
    this.orderId,
    required this.type,
    this.metadata,
    this.isRead = false,
    this.createdAt,
  });

factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      orderId: json['order_id'] as String?,
      type: json['type'] as String,
      metadata: json['metadata'] as Map<String, dynamic>?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: parseSupabaseTimestamp(json['created_at']),
    );
  }

  /// رابط صورة اختياري (إشعار عام) يُعرض داخل الإشعار نفسه.
  String? get imageUrl {
    if (metadata == null) return null;
    final url = metadata!['image_url'] as String?;
    return (url == null || url.isEmpty) ? null : url;
  }

  /// هل الرابط ملف صورة مباشر (لا صفحة ويب)؟ الرسائل القديمة قد تحمل رابط
  /// صفحة Google Images (`google.com/imgres?...`) في `image_url`؛ تحميلها في
  /// `Image.network` يفشل ويترك مساحة فارغة، فنرفضها قبل المحاولة.
  static bool isDirectImageUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return false;
    }
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    // مسار التخزين العام عند Supabase قد يخلو من امتداد ظاهر — نقبله كصورة.
    if (path.contains('/storage/v1/object/public/')) return true;
    final isGoogle = host == 'google.com' || host.endsWith('.google.com');
    if (isGoogle &&
        (path.startsWith('/imgres') || path.startsWith('/url'))) {
      return false;
    }
    final isBing = host == 'bing.com' || host.endsWith('.bing.com');
    if (isBing && path.startsWith('/images')) return false;
    const imageExtensions = <String>[
      '.jpg',
      '.jpeg',
      '.png',
      '.webp',
      '.gif',
      '.avif',
      '.bmp',
    ];
    return imageExtensions.any(path.endsWith);
  }

  /// صورة قابلة للعرض فعلًا (رابط صورة مباشر). تُستخدم بدل `imageUrl != null`
  /// عند بناء الواجهة حتى لا يظهر فراغ مكان صورة صفحة.
  bool get hasUsableImage {
    final url = imageUrl;
    return url != null && isDirectImageUrl(url);
  }

  /// deep link اختياري (إشعار عام) يوجّه المستخدم لمكان محدد داخل التطبيق.
  String? get deepLink {
    if (metadata == null) return null;
    final link = metadata!['deep_link'] as String?;
    return (link == null || link.isEmpty) ? null : link;
  }

  /// معرّف تذكرة الدعم في إشعار `support_reply` — يفتح شاشة تفاصيل التذكرة.
  String? get supportTicketId {
    if (metadata == null) return null;
    final id = metadata!['ticket_id']?.toString();
    return (id == null || id.isEmpty) ? null : id;
  }

  /// معرّف الجهاز في إشعار `new_device_login` — يخفي الإشعار على الجهاز نفسه
  /// (اللي تم الدخول منه) ويحدّد الجهاز الذي ينهي المستخدم جلسته من غيره.
  String? get deviceId {
    final id = metadata?['device_id']?.toString().trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  /// منصة الجهاز في إشعار `new_device_login` (`android` / `ios` / `web`).
  String? get devicePlatform {
    final platform = metadata?['platform']?.toString().trim().toLowerCase();
    return (platform == null || platform.isEmpty) ? null : platform;
  }

  /// إحداثيات لحظة تسجيل الدخول (يكتبها `register_device_token`) — غائبة إذا
  /// لم تكن صلاحية الموقع ممنوحة على الجهاز الجديد وقت الدخول.
  double? get loginLatitude => _coordinate(metadata?['lat'], 90);
  double? get loginLongitude => _coordinate(metadata?['lng'], 180);

  static double? _coordinate(Object? raw, double limit) {
    final value = raw is num ? raw.toDouble() : double.tryParse('${raw ?? ''}');
    if (value == null || !value.isFinite || value.abs() > limit) return null;
    return value;
  }

  /// هل القيمة رابط خارجي (يبدأ بـ http:// أو https://) يُفتح في المتصفح؟
  static bool isExternalLink(String value) =>
      value.startsWith('http://') || value.startsWith('https://');

  /// يفتح رابط ويب داخل متصفح مضمّن داخل التطبيق (بند 26) بدل الخروج للمتصفح
  /// الخارجي، حتى لا يفقد المستخدم مكانه في التطبيق. تفاصيل المخططات المسموحة
  /// في [LinkOpener].
  static Future<void> launchExternal(String url) => LinkOpener.openInApp(url);

  // ── Keep in sync with the edge function ───────────────────────────────────
  // The SAME text is built for PUSH delivery (in the recipient's stored
  // language) by supabase/functions/send-push-notification/notification_text.ts.
  // That file carries the FORWARD comment (edge branch → Flutter ARB key); this
  // block is the reverse pointer (ARB key → edge branch).
  //
  // Type → ARB keys (lib/l10n/app_ar.arb + lib/l10n/app_en.arb):
  //   new_order        notificationTitleNewOrder /
  //                    notificationBodyNewOrderWithService | notificationBodyNewOrder
  //   price_offer      notificationTitlePriceOffer /
  //                    notificationBodyPriceOfferWithService | notificationBodyPriceOffer
  //                    | notificationBodyPriceOfferReceived
  //   order_confirmed  notificationTitleOrderConfirmed /
  //                    notificationBodyOrderConfirmedForProvider
  //   order_rejected   notificationTitleOrderRejected | notificationTitleOrderRejectedForProvider /
  //                    notificationBodyOrderRejectedWithProvider | notificationBodyOrderRejected
  //                    | notificationBodyOrderRejectedForProvider (metadata.by == 'owner')
  //   order_cancelled  notificationTitleOrderCancelled /
  //                    notificationBodyOrderCancelled | notificationBodyOrderCancelledForProvider
  //                    (metadata.by == 'owner'); metadata.admin_note as-is
  //                    (metadata.by == 'admin' — إلغاء إداري بسببه)
  //   order_completed  notificationTitleOrderCompleted / notificationBodyOrderCompleted
  //   order_completion_request  notificationTitleCompletionRequest /
  //                    notificationBodyCompletionRequest
  //   order_completion_reminder notificationTitleCompletionReminder /
  //                    notificationBodyCompletionReminder
  //   shift_started    notificationTitleShiftStarted / notificationBodyShiftStarted
  //   shift_ended      notificationTitleShiftEnded / notificationBodyShiftEnded
  //   rating_received  notificationTitleRatingReceived /
  //                    notificationBodyRatingWithValue | notificationBodyRating
  //   new_message      notificationTitleNewMessage / notificationBodyNewMessage
  //   price_change_request    notificationTitlePriceChangeRequest /
  //                    notificationBodyPriceChangeRequest
  //   price_change_approved   notificationTitlePriceChangeApproved /
  //                    notificationBodyPriceChangeApproved
  //   price_change_rejected   notificationTitlePriceChangeRejected /
  //                    notificationBodyPriceChangeRejected
  //   price_change_continued  notificationTitlePriceChangeContinued /
  //                    notificationBodyPriceChangeContinued
  //   price_change_expired    notificationTitlePriceChangeExpired /
  //                    notificationBodyPriceChangeExpired (same text for both sides)
  //   order_withdrawn_after_inspection notificationTitleOrderWithdrawnAfterInspection /
  //                    notificationBodyOrderWithdrawnAfterInspection
  //   order_location_required notificationTitleOrderLocationRequired /
  //                    notificationBodyOrderLocationRequired
  //   order_cancel_pending    notificationTitleOrderCancelPending /
  //                    notificationBodyOrderCancelPending
  //   order_provider_stationary notificationTitleOrderProviderStationary /
  //                    notificationBodyOrderProviderStationary (metadata.minutes)
  //   order_provider_wandering  notificationTitleOrderProviderWandering /
  //                    notificationBodyOrderProviderWandering
  //   order_stationary_reminder notificationTitleOrderStationaryReminder /
  //                    notificationBodyOrderStationaryReminder (metadata.minutes)
  //   order_route_reminder      notificationTitleOrderRouteReminder /
  //                    notificationBodyOrderRouteReminder
  //   sos_request      notificationTitleSosRequest / notificationBodySosRequest
  //   sos_accepted     notificationTitleSosAccepted / notificationBodySosAccepted
  //   sos_failed       notificationTitleSosFailed / notificationBodySosFailed
  //   sos_cancelled    notificationTitleSosCancelled / notificationBodySosCancelled
  //   sos_provider_withdrew notificationTitleSosProviderWithdrew /
  //                    notificationBodySosProviderWithdrew
  //   report_reviewed    notificationTitleReportReviewed /
  //                    notificationBodyReportReviewedConfirmed |
  //                    notificationBodyReportReviewedDismissed (metadata.decision)
  //   support_reply    notificationTitleSupportReply /
  //                    notificationBodySupportReply | notificationBodySupportReplyNoSubject
  //                    (metadata.subject); tap → /support/ticket?id=metadata.ticket_id
  //   new_device_login notificationTitleNewDeviceLogin /
  //                    notificationBodyNewDeviceLogin (metadata.platform)
  //   provider_verified notificationTitleProviderVerified /
  //                    notificationBodyProviderVerified (metadata.deep_link = home)
  //                    — cron congratulation once the 2-day verification age passes
  //   order_offer      notificationTitleOrderOffer /
  //                    notificationBodyOrderOfferWithService | notificationBodyOrderOffer
  //                    (service suffix; metadata.source = auto|manual, expires_at)
  //   offer_rejected   notificationTitleOfferRejected /
  //                    notificationBodyOfferRejectedWithDriver | notificationBodyOfferRejected
  //                    (metadata.driver_name — للمدير فقط)
  //   offer_expired    notificationTitleOfferExpired /
  //                    notificationBodyOfferExpiredWithUnit | notificationBodyOfferExpired
  //                    (metadata.unit_label، reason = unit_offline عند خروج الوحدة)
  //   offer_exhausted  notificationTitleOfferExhausted /
  //                    notificationBodyOfferExhaustedWithService | notificationBodyOfferExhausted
  //   broadcast        metadata.title_en|title and metadata.body_en|body,
  //                    fallback notificationTitleBroadcast + empty body
  //   default          notificationTitleDefault / notificationBodyDefault
  //   time ago (client only) notificationTimeNow, notificationTimeMinutes,
  //                    notificationTimeHours, notificationTimeDays
  //   currency         egp
  //   service label    service_types.name_ar|name_en for metadata.service_type_id
  //                    (serviceTypeNameResolver), else metadata.service_name;
  //                    when neither resolves, the suffix is omitted — same as
  //                    resolveServiceName in the edge module.

  /// حقن اختياري: service_type_id → اسم الخدمة بصيغته المحلية من جدول
  /// service_types (name_ar / name_en) — يُضبط عند الإقلاع (main.dart) عبر
  /// ServiceTypeDirectory. إن لم يُحقن أو لم تُحمّل البيانات بعد نرجع إلى
  /// metadata.service_name المحفوظ عند إنشاء الإشعار (عربي فقط).
  static String? Function(String serviceTypeId, bool isArabic)?
      serviceTypeNameResolver;

  /// مطابق تمامًا لـ resolveServiceName في
  /// supabase/functions/send-push-notification/notification_text.ts
  static String? resolveServiceName(
    Map<String, dynamic>? metadata,
    String? serviceNameFromDb,
  ) {
    final fromDb = _nonEmpty(serviceNameFromDb);
    if (fromDb != null) return fromDb;
    if (metadata == null) return null;
    return _nonEmpty(metadata['service_name'] as String?);
  }

  /// نصوص localized تحتفظ بالعربية كلغة افتراضية حين لا يتوفّر [l10n]
  /// (اختبارات معزولة بدون delegates) — فالحقيقة الوحيدة هي ملفات ARB.
  static AppLocalizations _texts(AppLocalizations? l10n) =>
      l10n ?? AppLocalizationsAr();

  static String? _nonEmpty(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// اسم الخدمة في لغة العارض: أولاً من service_types عبر service_type_id،
  /// ثم من metadata.service_name، ثم null (يعني: لا تُعرض اللاحقة).
  String? _localizedServiceName(AppLocalizations texts) {
    final typeId = metadata?['service_type_id'] as String?;
    String? fromDb;
    if (typeId != null && typeId.isNotEmpty) {
      fromDb = serviceTypeNameResolver?.call(
        typeId,
        texts.localeName.startsWith('ar'),
      );
    }
    return resolveServiceName(metadata, fromDb);
  }

  String localizedTitle(AppLocalizations? l10n) {
    final texts = _texts(l10n);
    if (type == 'broadcast' && metadata != null) {
      final english = !texts.localeName.startsWith('ar');
      final title = english
          ? _nonEmpty(metadata!['title_en'] as String?) ??
              _nonEmpty(metadata!['title'] as String?)
          : _nonEmpty(metadata!['title'] as String?);
      if (title != null) return title;
      return texts.notificationTitleBroadcast;
    }
    final by = metadata == null ? null : _nonEmpty(metadata!['by'] as String?);
    switch (type) {
      case 'new_order':
        return texts.notificationTitleNewOrder;
      case 'price_offer':
        return texts.notificationTitlePriceOffer;
      case 'order_confirmed':
        return texts.notificationTitleOrderConfirmed;
      case 'order_rejected':
        if (by == 'owner') {
          return texts.notificationTitleOrderRejectedForProvider;
        }
        return texts.notificationTitleOrderRejected;
      case 'order_cancelled':
        return texts.notificationTitleOrderCancelled;
      case 'order_completed':
        return texts.notificationTitleOrderCompleted;
      case 'order_completion_request':
        return texts.notificationTitleCompletionRequest;
      case 'order_completion_reminder':
        return texts.notificationTitleCompletionReminder;
      case 'shift_started':
        return texts.notificationTitleShiftStarted;
      case 'shift_ended':
        return texts.notificationTitleShiftEnded;
      case 'rating_received':
        return texts.notificationTitleRatingReceived;
      case 'new_message':
        return texts.notificationTitleNewMessage;
      case 'price_change_request':
        return texts.notificationTitlePriceChangeRequest;
      case 'price_change_approved':
        return texts.notificationTitlePriceChangeApproved;
      case 'price_change_rejected':
        return texts.notificationTitlePriceChangeRejected;
      case 'price_change_continued':
        return texts.notificationTitlePriceChangeContinued;
      case 'price_change_expired':
        return texts.notificationTitlePriceChangeExpired;
      case 'order_withdrawn_after_inspection':
        return texts.notificationTitleOrderWithdrawnAfterInspection;
      case 'order_location_required':
        return texts.notificationTitleOrderLocationRequired;
      case 'order_cancel_pending':
        return texts.notificationTitleOrderCancelPending;
      case 'order_provider_stationary':
        return texts.notificationTitleOrderProviderStationary;
      case 'order_provider_wandering':
        return texts.notificationTitleOrderProviderWandering;
      case 'order_stationary_reminder':
        return texts.notificationTitleOrderStationaryReminder;
      case 'order_route_reminder':
        return texts.notificationTitleOrderRouteReminder;
      case 'sos_request':
        return texts.notificationTitleSosRequest;
      case 'sos_accepted':
        return texts.notificationTitleSosAccepted;
      case 'sos_failed':
        return texts.notificationTitleSosFailed;
      case 'sos_cancelled':
        return texts.notificationTitleSosCancelled;
      case 'sos_provider_withdrew':
        return texts.notificationTitleSosProviderWithdrew;
      case 'account_warning':
        return texts.notificationTitleAccountWarning;
      case 'report_reviewed':
        return texts.notificationTitleReportReviewed;
      case 'support_reply':
        return texts.notificationTitleSupportReply;
      case 'join_request':
        return texts.notificationTitleJoinRequest;
      case 'join_approved':
        return texts.notificationTitleJoinApproved;
      case 'join_rejected':
        return texts.notificationTitleJoinRejected;
      case 'unit_assigned':
        return texts.notificationTitleUnitAssigned;
      case 'removed_from_org':
        return texts.notificationTitleRemovedFromOrg;
      case 'driver_left':
        return texts.notificationTitleDriverLeft;
      case 'order_offer':
        return texts.notificationTitleOrderOffer;
      case 'offer_rejected':
        return texts.notificationTitleOfferRejected;
      case 'offer_expired':
        return texts.notificationTitleOfferExpired;
      case 'offer_exhausted':
        return texts.notificationTitleOfferExhausted;
      case 'new_device_login':
        return texts.notificationTitleNewDeviceLogin;
      case 'provider_verified':
        return texts.notificationTitleProviderVerified;
      default:
        return texts.notificationTitleDefault;
    }
  }

  String localizedBody(AppLocalizations? l10n) {
    final texts = _texts(l10n);
    final meta = metadata;

    if (type == 'broadcast') {
      if (meta == null) return '';
      final english = !texts.localeName.startsWith('ar');
      final body = english
          ? _nonEmpty(meta['body_en'] as String?) ??
              _nonEmpty(meta['body'] as String?)
          : _nonEmpty(meta['body'] as String?);
      return body ?? '';
    }

    final providerName =
        meta == null ? null : _nonEmpty(meta['provider_name'] as String?);
    final by = meta == null ? null : _nonEmpty(meta['by'] as String?);
    final price = meta?['price'];
    final oldPrice = meta?['old_price'];
    final newPrice = meta?['new_price'];
    final rating = meta?['rating'];
    final minutes = meta?['minutes'];
    final serviceName = _localizedServiceName(texts);
    final currency = texts.egp;

    switch (type) {
      case 'price_offer':
        if (providerName != null && price != null) {
          if (serviceName != null) {
            return texts.notificationBodyPriceOfferWithService(
              providerName,
              '$price',
              currency,
              serviceName,
            );
          }
          return texts.notificationBodyPriceOffer(
            providerName,
            '$price',
            currency,
          );
        }
        return texts.notificationBodyPriceOfferReceived;
      case 'order_confirmed':
        return texts.notificationBodyOrderConfirmedForProvider;
      case 'order_rejected':
        if (by == 'owner') {
          return texts.notificationBodyOrderRejectedForProvider;
        }
        if (providerName != null) {
          return texts.notificationBodyOrderRejectedWithProvider(providerName);
        }
        return texts.notificationBodyOrderRejected;
      case 'order_cancelled':
        // إلغاء إداري من لوحة التحكم: نص الإشعار = سبب الإدارة نفسه.
        if (by == 'admin') {
          final adminNote =
              meta == null ? null : _nonEmpty(meta['admin_note'] as String?);
          if (adminNote != null) return adminNote;
        }
        if (by == 'owner') {
          return texts.notificationBodyOrderCancelledForProvider;
        }
        return texts.notificationBodyOrderCancelled;
      case 'new_order':
        if (serviceName != null) {
          return texts.notificationBodyNewOrderWithService(serviceName);
        }
        return texts.notificationBodyNewOrder;
      case 'order_completed':
        return texts.notificationBodyOrderCompleted;
      case 'order_completion_request':
        return texts.notificationBodyCompletionRequest;
      case 'order_completion_reminder':
        return texts.notificationBodyCompletionReminder;
      case 'rating_received':
        if (rating != null) {
          return texts.notificationBodyRatingWithValue('$rating');
        }
        return texts.notificationBodyRating;
      case 'shift_started':
        return texts.notificationBodyShiftStarted;
      case 'shift_ended':
        return texts.notificationBodyShiftEnded;
      case 'new_message':
        return texts.notificationBodyNewMessage;
      case 'price_change_request':
        return texts.notificationBodyPriceChangeRequest(
          '$oldPrice',
          '$newPrice',
          currency,
        );
      case 'price_change_approved':
        return texts.notificationBodyPriceChangeApproved('$newPrice', currency);
      case 'price_change_rejected':
        return texts.notificationBodyPriceChangeRejected('$newPrice', currency);
      case 'price_change_continued':
        return texts.notificationBodyPriceChangeContinued('$price', currency);
      case 'price_change_expired':
        return texts.notificationBodyPriceChangeExpired;
      case 'order_withdrawn_after_inspection':
        return texts.notificationBodyOrderWithdrawnAfterInspection;
      case 'order_location_required':
        return texts.notificationBodyOrderLocationRequired;
      case 'order_cancel_pending':
        return texts.notificationBodyOrderCancelPending;
      case 'order_provider_stationary':
        return texts.notificationBodyOrderProviderStationary(
          (minutes as num?)?.toInt() ?? 0,
        );
      case 'order_provider_wandering':
        return texts.notificationBodyOrderProviderWandering;
      case 'order_stationary_reminder':
        return texts.notificationBodyOrderStationaryReminder(
          (minutes as num?)?.toInt() ?? 0,
        );
      case 'order_route_reminder':
        return texts.notificationBodyOrderRouteReminder;
      case 'sos_request':
        return texts.notificationBodySosRequest(
          _nonEmpty(meta?['service_name'] as String?) ?? 'ونش',
        );
      case 'sos_accepted':
        return texts.notificationBodySosAccepted;
      case 'sos_failed':
        return texts.notificationBodySosFailed;
      case 'sos_cancelled':
        return texts.notificationBodySosCancelled;
      case 'sos_provider_withdrew':
        return texts.notificationBodySosProviderWithdrew;
      case 'account_warning':
        // الرسالة اللي كتبها الأدمن بنفسه هي الأدق؛ الافتراضي للمراجعة السريعة.
        return meta == null
            ? texts.notificationBodyAccountWarning
            : (_nonEmpty(meta['note'] as String?) ??
                  texts.notificationBodyAccountWarning);
      case 'report_reviewed':
        return meta?['decision'] == 'confirmed'
            ? texts.notificationBodyReportReviewedConfirmed
            : texts.notificationBodyReportReviewedDismissed;
      case 'support_reply': {
        final subject = meta == null ? null : _nonEmpty(meta['subject'] as String?);
        return subject == null
            ? texts.notificationBodySupportReplyNoSubject
            : texts.notificationBodySupportReply(subject);
      }
      case 'join_request': {
        final driverName =
            meta == null ? null : _nonEmpty(meta['driver_name'] as String?);
        return driverName == null
            ? texts.notificationBodyJoinRequestGeneric
            : texts.notificationBodyJoinRequest(driverName);
      }
      case 'join_approved': {
        final orgName =
            meta == null ? null : _nonEmpty(meta['workshop_name'] as String?);
        final unitLabel =
            meta == null ? null : _nonEmpty(meta['unit_label'] as String?);
        return (orgName != null && unitLabel != null)
            ? texts.notificationBodyJoinApproved(orgName, unitLabel)
            : texts.notificationBodyJoinApprovedGeneric;
      }
      case 'join_rejected': {
        final orgName =
            meta == null ? null : _nonEmpty(meta['workshop_name'] as String?);
        return orgName == null
            ? texts.notificationBodyJoinRejectedGeneric
            : texts.notificationBodyJoinRejected(orgName);
      }
      case 'unit_assigned': {
        final orgName =
            meta == null ? null : _nonEmpty(meta['workshop_name'] as String?);
        return orgName == null
            ? texts.notificationBodyUnitAssignedGeneric
            : texts.notificationBodyUnitAssigned(orgName);
      }
      case 'removed_from_org': {
        final orgName =
            meta == null ? null : _nonEmpty(meta['workshop_name'] as String?);
        return orgName == null
            ? texts.notificationBodyRemovedFromOrgGeneric
            : texts.notificationBodyRemovedFromOrg(orgName);
      }
      case 'driver_left': {
        final driverName =
            meta == null ? null : _nonEmpty(meta['driver_name'] as String?);
        return driverName == null
            ? texts.notificationBodyDriverLeftGeneric
            : texts.notificationBodyDriverLeft(driverName);
      }
      // توزيع عروض المؤسسة: العرض للسواق، والرفض/انتهاء المهلة/نفاد
      // الوحدات للمدير. النص يظل مفهوماً لو وصلت البيانات ناقصة.
      case 'order_offer':
        return serviceName == null
            ? texts.notificationBodyOrderOffer
            : texts.notificationBodyOrderOfferWithService(serviceName);
      case 'offer_rejected': {
        final driverName =
            meta == null ? null : _nonEmpty(meta['driver_name'] as String?);
        return driverName == null
            ? texts.notificationBodyOfferRejected
            : texts.notificationBodyOfferRejectedWithDriver(driverName);
      }
      case 'offer_expired': {
        final unitLabel =
            meta == null ? null : _nonEmpty(meta['unit_label'] as String?);
        return unitLabel == null
            ? texts.notificationBodyOfferExpired
            : texts.notificationBodyOfferExpiredWithUnit(unitLabel);
      }
      case 'offer_exhausted':
        return serviceName == null
            ? texts.notificationBodyOfferExhausted
            : texts.notificationBodyOfferExhaustedWithService(serviceName);
      case 'new_device_login':
        return texts.notificationBodyNewDeviceLogin;
      case 'provider_verified':
        return texts.notificationBodyProviderVerified;
      default:
        return texts.notificationBodyDefault;
    }
  }

  IconData get icon {
    switch (type) {
      case 'price_offer':
        return Icons.request_quote_rounded;
      case 'order_confirmed':
        return Icons.check_circle_rounded;
      case 'order_rejected':
        return Icons.cancel_rounded;
      case 'order_cancelled':
        return Icons.stop_circle_rounded;
      case 'new_order':
        return Icons.add_circle_outline_rounded;
      case 'order_completed':
        return Icons.check_circle_rounded;
      case 'order_completion_request':
      case 'order_completion_reminder':
        return Icons.pending_actions_rounded;
      case 'rating_received':
        return Icons.star_rounded;
      case 'shift_started':
        return Icons.alarm_on_rounded;
      case 'shift_ended':
        return Icons.alarm_off_rounded;
      case 'new_message':
        return Icons.chat_rounded;
      case 'price_change_request':
      case 'price_change_approved':
      case 'price_change_rejected':
      case 'price_change_continued':
      case 'price_change_expired':
        return Icons.price_change_rounded;
      case 'order_withdrawn_after_inspection':
        return Icons.person_off_rounded;
      case 'order_location_required':
        return Icons.location_off_rounded;
      case 'order_cancel_pending':
        return Icons.warning_amber_rounded;
      case 'order_provider_stationary':
      case 'order_stationary_reminder':
        return Icons.local_parking_rounded;
      case 'order_provider_wandering':
      case 'order_route_reminder':
        return Icons.alt_route_rounded;
      case 'sos_request':
        return Icons.emergency_share_rounded;
      case 'sos_accepted':
        return Icons.check_circle_rounded;
      case 'sos_failed':
        return Icons.cancel_rounded;
      case 'sos_cancelled':
        return Icons.stop_circle_rounded;
      case 'sos_provider_withdrew':
        return Icons.person_off_rounded;
      case 'account_warning':
        return Icons.gpp_maybe_rounded;
      case 'report_reviewed':
        return Icons.fact_check_rounded;
      case 'support_reply':
        return Icons.support_agent_rounded;
      case 'join_request':
        return Icons.person_add_alt_1_rounded;
      case 'join_approved':
        return Icons.verified_user_rounded;
      case 'join_rejected':
        return Icons.person_off_rounded;
      case 'unit_assigned':
        return Icons.directions_car_rounded;
      case 'removed_from_org':
        return Icons.person_remove_rounded;
      case 'driver_left':
        return Icons.person_off_rounded;
      case 'order_offer':
        return Icons.assignment_turned_in_rounded;
      case 'offer_rejected':
        return Icons.assignment_return_rounded;
      case 'offer_expired':
        return Icons.timer_off_rounded;
      case 'offer_exhausted':
        return Icons.group_off_rounded;
      case 'new_device_login':
        return Icons.devices_rounded;
      case 'provider_verified':
        return Icons.verified_rounded;
      case 'broadcast':
        return Icons.campaign_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  /// اللون حسب حالة الإشعار:
  ///  - أخضر: طلب تم (مؤكد / مكتمل)
  ///  - أحمر: طلب مرفوض (سواء من طرف أو آخر) / ملغى
  ///  - برتقالي: في انتظار الرد (طلب جديد / عرض سعر)
  Color get color {
    switch (type) {
      case 'order_confirmed':
      case 'order_completed':
        return AppColors.notifSuccess;
      case 'order_rejected':
      case 'order_cancelled':
        return AppColors.notifDanger;
      case 'price_offer':
      case 'new_order':
      case 'order_completion_request':
      case 'order_completion_reminder':
        return AppColors.notifPending;
      case 'rating_received':
        return AppColors.notifRating;
      case 'price_change_request':
        return AppColors.notifPending;
      case 'support_reply':
        return AppColors.notifSuccess;
      case 'order_location_required':
      case 'order_cancel_pending':
      case 'order_provider_stationary':
      case 'order_provider_wandering':
      case 'order_stationary_reminder':
      case 'order_route_reminder':
        return AppColors.notifPending;
      case 'price_change_approved':
      case 'price_change_continued':
        return AppColors.notifSuccess;
      case 'price_change_rejected':
      case 'order_withdrawn_after_inspection':
        return AppColors.notifDanger;
      case 'sos_request':
        return AppColors.notifPending;
      case 'sos_accepted':
        return AppColors.notifSuccess;
      case 'sos_failed':
      case 'sos_provider_withdrew':
      case 'account_warning':
        return AppColors.notifDanger;
      case 'sos_cancelled':
        return AppColors.notifDefault;
      case 'price_change_expired':
        return AppColors.notifDefault;
      case 'join_request':
      case 'unit_assigned':
      case 'driver_left':
        return AppColors.notifPending;
      case 'new_device_login':
        return AppColors.notifPending;
      case 'join_approved':
        return AppColors.notifSuccess;
      case 'provider_verified':
        return AppColors.notifSuccess;
      case 'join_rejected':
      case 'removed_from_org':
        return AppColors.notifDanger;
      case 'shift_started':
        return AppColors.notifSuccess;
      case 'shift_ended':
        return AppColors.notifDefault;
      case 'broadcast':
        return AppColors.notifBroadcast;
      default:
        return AppColors.notifDefault;
    }
  }

  /// الناتج هو "منذ ..." محسوباً ضد مرجع [asOf] (يُفترض أنه زمن الخادم UTC) لا
  /// ضد ساعة الجهاز — فالجهاز ذو ساعة غير مزامنة لا يغيّر ما يراه المستخدم.
  /// إذا سقط [asOf] نستخدم ServerClock.instance.now كملاذ أخير.
  String timeAgo([DateTime? asOf, AppLocalizations? l10n]) {
    if (createdAt == null) return '';
    final texts = _texts(l10n);
    final now = (asOf ?? ServerClock.instance.now).toUtc();
    final created = createdAt!;
    final diff = now.isBefore(created) ? Duration.zero : now.difference(created);
    if (diff.inMinutes < 1) return texts.notificationTimeNow;
    if (diff.inMinutes < 60) {
      return texts.notificationTimeMinutes(diff.inMinutes);
    }
    if (diff.inHours < 24) return texts.notificationTimeHours(diff.inHours);
    return texts.notificationTimeDays(diff.inDays);
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';

/// ترجمة أكواد أخطاء RPC المعروفة (تلك التي تطلقها دوال Postgres، أو أكواد
/// Postgrest مثل 23505) إلى رسائل واضحة للمستخدم عبر ARB، مع رسالة عامة عند
/// أي خطأ غير متوقع.
class RpcErrorTranslator {
  /// أكواد الأخطاء المعروفة التي نترجمها (ما عداها يُترك للرسالة العامة).
  static const Set<String> _knownCodes = {
    'ORDER_NOT_FOUND',
    'NOT_OWNER',
    'ORDER_NOT_PENDING',
    'NOT_ASSIGNED',
    'NOT_PROVIDER',
    'INVALID_PRICE',
    'NOT_PRICED_OR_NOT_OWNER',
    'NOT_CONFIRMED_OR_NOT_PROVIDER',
    'INVALID_RATING',
    'ORDER_NOT_COMPLETED',
    'ALREADY_RATED',
    'ORDER_NOT_FOUND_OR_FORBIDDEN',
    'OWNER_NATIONAL_ID_MISSING',
    'OWNER_NATIONAL_ID_INVALID',
    '23505',
    'PROVIDER_UNAVAILABLE',
    'PROVIDER_BUSY',
    'ORDER_TAKEN',
    'TOO_MANY_ATTACHMENTS',
    'INVALID_ATTACHMENT_URL',
    'NOT_AUTHENTICATED',
    'PHONE_NOT_VERIFIED',
    'PHONE_CHANGE_REQUIRES_OTP',
    'VEHICLE_NOT_FOUND',
    'VEHICLE_TRIM_NOT_FOUND',
    'INVALID_MODEL_YEAR',
    'VEHICLE_COLOR_NOT_FOUND',
    'INVALID_PLATE',
    'SUPPORT_INVALID_KIND',
    'SUPPORT_INVALID_SUBJECT',
    'SUPPORT_INVALID_BODY',
    'SUPPORT_INVALID_CATEGORY',
    'SUPPORT_INVALID_CONTACT',
    'SUPPORT_INVALID_ATTACHMENT',
    'SUPPORT_RATE_LIMITED',
    'PRICE_REVISION_EXISTS',
    'PRICE_REVISION_NOT_ALLOWED',
    'PRICE_REVISION_PENDING',
    'INVALID_REVISION_REASON',
    'REVISION_NOT_FOUND_OR_FORBIDDEN',
    'REVISION_ALREADY_DECIDED',
    'INVALID_REVISION_CHOICE',
    'UNAUTHENTICATED',
    // نجدة فورية (SOS)
    'ACTIVE_ORDER_EXISTS',
    'ACTIVE_ORDER_LIMIT',
    'PROVIDER_LOCATION_STALE',
    'OWNER_LOCATION_STALE',
    'PROVIDER_NOT_STALLED',
    'ORDER_NOT_CONFIRMED',
    'SOS_NO_PROVIDERS',
    'SOS_OFFER_EXPIRED',
    'INVALID_ETA',
    'NOT_SOS_ORDER',
    'INVALID_LATITUDE',
    'INVALID_LONGITUDE',
    'SERVICE_UNAVAILABLE',
    'OFFER_NOT_ACKNOWLEDGED',
    // بلاغات مرتبطة بالطلب
    'REPORT_ALREADY_SUBMITTED',
    'REPORT_BODY_TOO_SHORT',
    'ORDER_NOT_REPORTABLE',
    'NOT_REPORT_PARTICIPANT',
    // أسباب رفض العرض / تعديل السعر
    'REJECT_REASON_INVALID',
    'REJECTION_NOT_FOUND',
    // تفاصيل تذكرة الدعم
    'SUPPORT_TICKET_NOT_FOUND',
    // موقع عمل المزوّد
    'WORKPLACE_LOCATION_REQUIRED',
    // مراجعة التقييمات في لوحة الأدمن
    'RATING_NOT_FOUND',
    'RATING_NOT_PENDING',
    'INVALID_RATING_DECISION',
    // حظر المزوّدين
    'CANNOT_BLOCK_SELF',
    'INVALID_BLOCK_REASON',
    'BLOCK_REASON_TOO_LONG',
    // بلاغات التعليقات
    'REVIEW_NOT_FOUND',
    'CANNOT_REPORT_OWN_REVIEW',
    'REVIEW_REPORT_ALREADY_SUBMITTED',
  };

  /// ترجمة أي خطأ Supabase معكوس من دالة RPC إلى رسالة واضحة حسب [l10n].
  static String translate(Object error, AppLocalizations? l10n) {
    final code = _extractCode(error);
    if (code != null) {
      final message = _messageFor(code, l10n);
      if (message != null) return message;
    }
    return l10n?.rpcErrorGeneric ?? 'حدث خطأ في الاتصال، حاول مرة أخرى.';
  }

  static String? _messageFor(String code, AppLocalizations? l10n) {
    switch (code) {
      case 'ORDER_NOT_FOUND':
        return l10n?.rpcErrorOrderNotFound ?? 'الطلب غير موجود أو تم حذفه.';
      case 'NOT_OWNER':
        return l10n?.rpcErrorNotOwner ??
            'ليس لديك صلاحية للقيام بهذا الإجراء على هذا الطلب.';
      case 'ORDER_NOT_PENDING':
        return l10n?.rpcErrorOrderNotPending ??
            'لم يعد الطلب متاحاً، ربما تمت معالجته أو إلغاؤه.';
      case 'NOT_ASSIGNED':
        return l10n?.rpcErrorNotAssigned ?? 'الطلب لم يُسنَد لأي مزوّد بعد.';
      case 'NOT_PROVIDER':
        return l10n?.rpcErrorNotProvider ??
            'ليس لديك صلاحية للتعامل مع هذا الطلب.';
      case 'INVALID_PRICE':
        return l10n?.rpcErrorInvalidPrice ??
            'السعر المُدخل غير صالح، تأكد من إدخال مبلغ صحيح أكبر من صفر.';
      case 'NOT_PRICED_OR_NOT_OWNER':
        return l10n?.rpcErrorNotPricedOrNotOwner ??
            'لا يوجد عرض سعر سارٍ لهذا الطلب، أو أنك لست صاحب الطلب.';
      case 'NOT_CONFIRMED_OR_NOT_PROVIDER':
        return l10n?.rpcErrorNotConfirmedOrNotProvider ??
            'الطلب غير مؤكد، أو أنك لست المزوّد المسند للمهمة.';
      case 'INVALID_RATING':
        return l10n?.rpcErrorInvalidRating ??
            'قيمة التقييم غير صالحة (يجب أن تكون بين 1 و5).';
      case 'ORDER_NOT_COMPLETED':
        return l10n?.rpcErrorOrderNotCompleted ??
            'لا يمكن تقييم الطلب قبل اكتماله.';
      case 'ALREADY_RATED':
        return l10n?.rpcErrorAlreadyRated ?? 'تم تقييم هذا الطلب من قبل.';
      case 'ORDER_NOT_FOUND_OR_FORBIDDEN':
        return l10n?.rpcErrorOrderNotFoundOrForbidden ??
            'الطلب غير موجود، أو ليس لك صلاحية للوصول إليه.';
      case 'OWNER_NATIONAL_ID_MISSING':
        return l10n?.rpcErrorOwnerNationalIdMissing ??
            'مطلوب إضافة رقم قومي صحيح لإتمام الطلب. يرجى تحديث بياناتك الشخصية.';
      case 'OWNER_NATIONAL_ID_INVALID':
        return l10n?.rpcErrorOwnerNationalIdInvalid ??
            'الرقم القومي المسجّل في حسابك غير صحيح. يرجى تحديثه من البيانات الشخصية.';
      case '23505':
        return l10n?.rpcErrorDuplicatePendingOrder ??
            'لديك طلب قيد الانتظار بالفعل. يمكنك إلغاؤه أو انتظاره قبل إنشاء طلب جديد.';
      case 'PROVIDER_UNAVAILABLE':
        return l10n?.rpcErrorProviderUnavailable ??
            'لم يعد هذا المزوّد متاحاً لاستقبال الطلب. جرّب مزوّداً آخر.';
      case 'PROVIDER_BUSY':
        return l10n?.rpcErrorProviderBusy ??
            'هذا المزوّد مشغول بطلب آخر الآن. جرّب مزوّداً آخر أو انتظره حتى ينهي طلبه الحالي.';
      case 'ORDER_TAKEN':
        return l10n?.rpcErrorOrderTaken ??
            'سبقك أحد سواقي المؤسسة إلى هذا الطلب. سيظهر لك طلب جديد قريباً.';
      case 'TOO_MANY_ATTACHMENTS':
        return l10n?.rpcErrorTooManyAttachments ??
            'عدد الصور كبير جداً (الحد الأقصى 10 صور).';
      case 'INVALID_ATTACHMENT_URL':
        return l10n?.rpcErrorInvalidAttachmentUrl ??
            'تعذّر التحقق من إحدى الصور المرفقة. يرجى المحاولة مرة أخرى.';
      case 'NOT_AUTHENTICATED':
        return l10n?.rpcErrorNotAuthenticated ??
            'انتهت الجلسة، يرجى تسجيل الدخول من جديد.';
      case 'PHONE_NOT_VERIFIED':
        return l10n?.rpcErrorPhoneNotVerified ??
            'يجب تأكيد رقم هاتفك أولًا لإتمام هذا الإجراء.';
      case 'PHONE_CHANGE_REQUIRES_OTP':
        return l10n?.rpcErrorPhoneChangeRequiresOtp ??
            'لتغيير رقم الهاتف يجب التحقق منه برمز SMS. استخدم زر تغيير الرقم.';
      case 'VEHICLE_NOT_FOUND':
        return l10n?.rpcErrorVehicleNotFound ??
            'لم يتم العثور على السيارة المختارة. ربما تم حذفها، اختر سيارة أخرى.';
      case 'VEHICLE_TRIM_NOT_FOUND':
        return l10n?.rpcErrorVehicleTrimNotFound ??
            'فئة السيارة المختارة غير متاحة. يرجى اختيار السيارة مرة أخرى.';
      case 'INVALID_MODEL_YEAR':
        return l10n?.rpcErrorInvalidModelYear ??
            'سنة الصنع لا تتوافق مع الجيل المختار. يرجى مراجعة بيانات السيارة.';
      case 'VEHICLE_COLOR_NOT_FOUND':
        return l10n?.rpcErrorVehicleColorNotFound ??
            'اللون المختار غير متاح. يرجى اختيار اللون مرة أخرى.';
      case 'INVALID_PLATE':
        return l10n?.rpcErrorInvalidPlate ??
            'بيانات اللوحة غير صحيحة. استخدم 3 حروف و3 أو 4 أرقام.';
      case 'SUPPORT_INVALID_KIND':
        return l10n?.rpcErrorSupportInvalidKind ?? 'نوع الرسالة غير صحيح.';
      case 'SUPPORT_INVALID_SUBJECT':
        return l10n?.rpcErrorSupportInvalidSubject ??
            'عنوان الموضوع يجب أن يكون بين 3 و120 حرفًا.';
      case 'SUPPORT_INVALID_BODY':
        return l10n?.rpcErrorSupportInvalidBody ??
            'نص الرسالة يجب أن يكون بين 10 و4000 حرف.';
      case 'SUPPORT_INVALID_CATEGORY':
        return l10n?.rpcErrorSupportInvalidCategory ??
            'التصنيف المختار طويل جدًا.';
      case 'SUPPORT_INVALID_CONTACT':
        return l10n?.rpcErrorSupportInvalidContact ??
            'تحقق من الاسم ورقم الهاتف (11 رقمًا يبدأ بـ 01).';
      case 'SUPPORT_INVALID_ATTACHMENT':
        return l10n?.rpcErrorSupportInvalidAttachment ??
            'تعذّر التحقق من الصورة المرفقة. أعد رفعها وحاول مجددًا.';
      case 'SUPPORT_RATE_LIMITED':
        return l10n?.rpcErrorSupportRateLimited ??
            'وصلت للحد الأقصى من الرسائل اليوم. حاول مرة أخرى لاحقًا.';
      case 'PRICE_REVISION_EXISTS':
        return l10n?.rpcErrorPriceRevisionExists ??
            'تم إرسال طلب تعديل سعر لهذا الطلب بالفعل، ولا يمكن إرسال طلب آخر.';
      case 'PRICE_REVISION_NOT_ALLOWED':
        return l10n?.rpcErrorPriceRevisionNotAllowed ??
            'لا يمكن تعديل السعر في حالة الطلب الحالية.';
      case 'PRICE_REVISION_PENDING':
        return l10n?.rpcErrorPriceRevisionPending ??
            'لا يمكن إكمال الطلب قبل حسم طلب تعديل السعر المعلّق.';
      case 'INVALID_REVISION_REASON':
        return l10n?.rpcErrorInvalidRevisionReason ??
            'اكتب سببًا واضحًا للتعديل (3 أحرف على الأقل).';
      case 'REVISION_NOT_FOUND_OR_FORBIDDEN':
        return l10n?.rpcErrorRevisionNotFoundOrForbidden ??
            'طلب تعديل السعر غير موجود أو ليس لك صلاحية الوصول إليه.';
      case 'REVISION_ALREADY_DECIDED':
        return l10n?.rpcErrorRevisionAlreadyDecided ??
            'تم حسم طلب تعديل السعر بالفعل.';
      case 'INVALID_REVISION_CHOICE':
        return l10n?.rpcErrorInvalidRevisionChoice ??
            'الخيار غير صحيح. اختر الإكمال بالسعر الأصلي أو الانسحاب.';
      case 'UNAUTHENTICATED':
        return l10n?.rpcErrorUnauthenticated ??
            'يلزم تسجيل الدخول لعرض رسائلك.';
      case 'ACTIVE_ORDER_EXISTS':
        return l10n?.rpcErrorActiveOrderExists ??
            'لديك طلب نشط بالفعل. تابع طلبك الحالي قبل إرسال نجدة جديدة.';
      case 'ACTIVE_ORDER_LIMIT':
        return l10n?.rpcErrorActiveOrderLimit ??
            'لديك طلبان نشطان بالفعل — تابع أحدهما قبل إرسال طلب جديد.';
      case 'PROVIDER_LOCATION_STALE':
        return l10n?.rpcErrorProviderLocationStale ??
            'لا يمكن إتمام الطلب: فعّل خدمة الموقع واترك التطبيق مفتوحًا حتى يتحدّث موقعك ثم أعد المحاولة.';
      case 'OWNER_LOCATION_STALE':
        return l10n?.rpcErrorOwnerLocationStale ??
            'لا يمكن إتمام الطلب الآن لأن العميل لا يشارك موقعه. تواصل معه لتفعيل الموقع ثم أعد المحاولة.';
      case 'PROVIDER_NOT_STALLED':
        return l10n?.rpcErrorProviderNotStalled ??
            'آخر تحديث لموقع المزوّد حديث — لا يمكن الإلغاء بهذا السبب الآن.';
      case 'ORDER_NOT_CONFIRMED':
        return l10n?.rpcErrorOrderNotConfirmed ??
            'هذا الطلب لم يعد في حالة مؤكدة — حدّث الصفحة.';
      case 'SOS_NO_PROVIDERS':
        return l10n?.rpcErrorSosNoProviders ??
            'لا يوجد مزوّد ونش متاح الآن في نطاقك. جرّب الاتصال بأحد الأرقام المقترحة.';
      case 'SOS_OFFER_EXPIRED':
        return l10n?.rpcErrorSosOfferExpired ??
            'انتهت مدة هذا العرض. سيُرسل الطلب لمزوّد آخر تلقائياً.';
      case 'INVALID_ETA':
        return l10n?.rpcErrorInvalidEta ??
            'وقت الوصول غير صالح. اختر أحد الخيارات المتاحة.';
      case 'NOT_SOS_ORDER':
        return l10n?.rpcErrorNotSosOrder ??
            'هذا الطلب ليس طلب نجدة فورية.';
      case 'INVALID_LATITUDE':
        return l10n?.rpcErrorInvalidLatitude ??
            'تعذّر تحديد موقعك بدقة. فعّل الموقع وأعد المحاولة.';
      case 'INVALID_LONGITUDE':
        return l10n?.rpcErrorInvalidLongitude ??
            'تعذّر تحديد موقعك بدقة. فعّل الموقع وأعد المحاولة.';
      case 'SERVICE_UNAVAILABLE':
        return l10n?.rpcErrorServiceUnavailable ??
            'خدمة النجدة غير متاحة حالياً. حاول بعد قليل.';
      case 'OFFER_NOT_ACKNOWLEDGED':
        return l10n?.rpcErrorOfferNotAcknowledged ??
            'أقرّ أولاً بما ذكره المزوّد قبل قبول السعر.';
      case 'REPORT_ALREADY_SUBMITTED':
        return l10n?.rpcErrorReportAlreadySubmitted ??
            'سبق أن أرسلت بلاغًا عن هذا الطلب، وهو قيد المراجعة.';
      case 'REPORT_BODY_TOO_SHORT':
        return l10n?.rpcErrorReportBodyTooShort ??
            'اكتب تفاصيل أوضح للمشكلة (10 أحرف على الأقل).';
      case 'ORDER_NOT_REPORTABLE':
        return l10n?.rpcErrorOrderNotReportable ??
            'لا يمكن الإبلاغ عن هذا الطلب في حالته الحالية.';
      case 'NOT_REPORT_PARTICIPANT':
        return l10n?.rpcErrorNotReportParticipant ??
            'هذا الطلب ليس لك، لا يمكنك الإبلاغ عنه.';
      case 'REJECT_REASON_INVALID':
        return l10n?.rpcErrorRejectReasonInvalid ??
            'سبب الرفض غير صالح. اختر أحد الأسباب أو ارفض بدون سبب.';
      case 'REJECTION_NOT_FOUND':
        return l10n?.rpcErrorRejectionNotFound ??
            'لا يوجد رفض مسجَّل لهذا الطلب، أو ليس لك صلاحية عرض سببه.';
      case 'SUPPORT_TICKET_NOT_FOUND':
        return l10n?.rpcErrorSupportTicketNotFound ??
            'التذكرة غير موجودة أو ليست لك.';
      case 'WORKPLACE_LOCATION_REQUIRED':
        return l10n?.rpcErrorWorkplaceLocationRequired ??
            'حدّد موقع ورشتك على الخريطة أولًا.';
      case 'RATING_NOT_FOUND':
        return l10n?.rpcErrorRatingNotFound ??
            'التقييم غير موجود أو تم حذفه.';
      case 'RATING_NOT_PENDING':
        return l10n?.rpcErrorRatingNotPending ??
            'تمت مراجعة هذا التقييم بالفعل.';
      case 'INVALID_RATING_DECISION':
        return l10n?.rpcErrorInvalidRatingDecision ??
            'قرار المراجعة غير صحيح.';
      case 'CANNOT_BLOCK_SELF':
        return l10n?.errCannotBlockSelf ?? 'لا يمكنك حظر نفسك.';
      case 'INVALID_BLOCK_REASON':
        return l10n?.rpcErrorInvalidBlockReason ??
            'سبب الحظر غير صالح. اختر سببًا من القائمة.';
      case 'BLOCK_REASON_TOO_LONG':
        return l10n?.rpcErrorBlockReasonTooLong ??
            'تفاصيل السبب طويلة. اختصرها في 300 حرف.';
      case 'REVIEW_NOT_FOUND':
        return l10n?.rpcErrorReviewNotFound ??
            'التعليق مش متاح للإبلاغ عنه (ربما اتشال).';
      case 'CANNOT_REPORT_OWN_REVIEW':
        return l10n?.rpcErrorCannotReportOwnReview ??
            'مش هينفع تبلّغ عن تعليقك أنت.';
      case 'REVIEW_REPORT_ALREADY_SUBMITTED':
        return l10n?.rpcErrorReviewReportAlreadySubmitted ??
            'سبق إنك بلّغت عن التعليق ده، وهو عند الإدارة.';
      default:
        return null;
    }
  }

  /// يستخرج رمز الخطأ: يفضّر كود Postgrest (مثل 23505) إن كان معروفاً لدينا،
  /// وإلا يعود لرسالة الاستثناء (كود مخصّص تطلقه دوال Postgres مثل P0001).
  static String? _extractCode(Object error) {
    if (error is PostgrestException) {
      final postgrestCode = error.code;
      if (postgrestCode != null && _knownCodes.contains(postgrestCode)) {
        return postgrestCode;
      }
      if (error.message.isNotEmpty) {
        return error.message;
      }
    }
    final raw = error.toString();
    final match = RegExp(r'([A-Z][A-Z_]+)').firstMatch(raw);
    return match?.group(1);
  }
}

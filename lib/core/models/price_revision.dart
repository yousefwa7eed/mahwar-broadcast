import '../utils/supabase_time.dart';

/// حالة سجل تعديل السعر بعد الكشف.
///
/// تُقرأ من عمود status في order_price_revisions، وقيمة غير معروفة تُترجم إلى
/// null (fail-closed: لا شاشة ولا أزرار قرار على حالة لا نفهمها).
enum PriceRevisionStatus { pending, approved, rejected }

/// اختيار المزوّد بعد رفض العميل — القيمتان الوحيدتان المقبولتان خادمياً.
class RevisionChoice {
  static const String continueOriginal = 'continue';
  static const String withdraw = 'withdraw';
}

PriceRevisionStatus? tryParsePriceRevisionStatus(String? value) {
  switch (value) {
    case 'pending':
      return PriceRevisionStatus.pending;
    case 'approved':
      return PriceRevisionStatus.approved;
    case 'rejected':
      return PriceRevisionStatus.rejected;
    default:
      return null;
  }
}

/// سجل «تعديل السعر بعد الكشف» — مراجعة واحدة فقط لكل طلب.
///
/// الجدول مقفول عن العميل (RLS + FORCE بلا أي policy، وكل الصلاحيات مسحوبة)،
/// فالقراءة تمرّ حصراً عبر get_order_price_revision، وهذا النموذج يطابق صفوفها.
class PriceRevision {
  final String id;
  final String orderId;
  final String providerId;
  final double oldPrice;
  final double newPrice;
  final String reason;
  final List<String> attachments;
  final PriceRevisionStatus? status;

  /// اختيار المزوّد بعد رفض العميل: 'continue' أو 'withdraw' (null قبل القرار).
  final String? providerChoice;
  final DateTime? respondDeadline;
  final DateTime? decidedAt;
  final DateTime? createdAt;

  const PriceRevision({
    required this.id,
    required this.orderId,
    required this.providerId,
    required this.oldPrice,
    required this.newPrice,
    required this.reason,
    this.attachments = const [],
    this.status,
    this.providerChoice,
    this.respondDeadline,
    this.decidedAt,
    this.createdAt,
  });

  factory PriceRevision.fromJson(Map<String, dynamic> json) {
    return PriceRevision(
      id: json['id'] as String,
      orderId: json['order_id'] as String,
      providerId: json['provider_id'] as String? ?? '',
      oldPrice: (json['old_price'] as num).toDouble(),
      newPrice: (json['new_price'] as num).toDouble(),
      reason: json['reason'] as String? ?? '',
      attachments: json['attachments'] != null
          ? List<String>.from(json['attachments'] as List)
          : const [],
      status: tryParsePriceRevisionStatus(json['status'] as String?),
      providerChoice: json['provider_choice'] as String?,
      respondDeadline: parseSupabaseTimestamp(json['respond_deadline']),
      decidedAt: parseSupabaseTimestamp(json['decided_at']),
      createdAt: parseSupabaseTimestamp(json['created_at']),
    );
  }

  bool get isPending => status == PriceRevisionStatus.pending;
  bool get isApproved => status == PriceRevisionStatus.approved;

  /// رفض تلقائي بانتهاء المهلة وليس بيد العميل: كرون الخادم يضبط decided_at
  /// عند أو بعد respond_deadline، أما رفض العميل فيقع قبل انتهائها.
  bool get wasExpired {
    final decided = decidedAt;
    final deadline = respondDeadline;
    return status == PriceRevisionStatus.rejected &&
        decided != null &&
        deadline != null &&
        !decided.isBefore(deadline);
  }

  /// العميل رفض (بقراره أو بانتهاء المهلة) ولم يختر المزوّد بعد: يُعرض عليه
  /// قرار «أكمل بالسعر الأصلي» أو «انسحب».
  bool get awaitsProviderDecision =>
      status == PriceRevisionStatus.rejected && providerChoice == null;

  /// تحويل نتيجة RPC (صف واحد أو قائمة صفوف) إلى نموذج، أو null عند الفراغ.
  static PriceRevision? fromRpcResult(Object? result) {
    if (result is Map) {
      return PriceRevision.fromJson(Map<String, dynamic>.from(result));
    }
    if (result is List && result.isNotEmpty && result.first is Map) {
      return PriceRevision.fromJson(
        Map<String, dynamic>.from(result.first as Map),
      );
    }
    return null;
  }
}

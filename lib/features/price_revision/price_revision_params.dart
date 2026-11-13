/// بُناة معاملات وإدخالات مسار تعديل السعر بعد الكشف.
///
/// Must match the exact PostgREST argument names of the SECURITY DEFINER
/// functions in the database (PostgREST resolves RPC by name + argument names,
/// so a wrong key fails with `PGRST202`).
///
/// Live signatures (migration 20261111193837_order_price_revision):
///   provider_request_price_change(p_order_id uuid, p_new_price numeric,
///                                 p_reason text, p_attachments text[])
///   owner_respond_price_change(p_revision_id uuid, p_approve boolean)
///   provider_decide_after_rejection(p_order_id uuid, p_choice text)
///   get_order_price_revision(p_order_id uuid) → setof order_price_revisions
library;

/// الحد الأقصى للمرفقات كما يفرضه قيد الجدول والدالة (≤ 5).
const int maxPriceRevisionAttachments = 5;

Map<String, dynamic> buildProviderPriceChangeParams({
  required String orderId,
  required double newPrice,
  required String reason,
  List<String>? attachments,
}) {
  return {
    'p_order_id': orderId,
    'p_new_price': newPrice,
    'p_reason': reason.trim(),
    'p_attachments':
        (attachments == null || attachments.isEmpty) ? null : attachments,
  };
}

Map<String, dynamic> buildOwnerRespondPriceChangeParams({
  required String revisionId,
  required bool approve,
}) {
  return {'p_revision_id': revisionId, 'p_approve': approve};
}

Map<String, dynamic> buildProviderRevisionDecisionParams({
  required String orderId,
  required String choice,
}) {
  return {'p_order_id': orderId, 'p_choice': choice};
}

Map<String, dynamic> buildGetOrderPriceRevisionParams({
  required String orderId,
}) {
  return {'p_order_id': orderId};
}

/// مسار التخزين لصورة مراجعة: نفس نمط صور الطلب (`orders/<ownerId>/<file>`)
/// حتى تقبله is_valid_order_attachment وتستطيع دالة التنظيف تحويله بأمان.
String priceRevisionAttachmentPath({
  required String ownerId,
  required int index,
  required String extension,
}) {
  return 'orders/$ownerId/revision_${DateTime.now().millisecondsSinceEpoch}_$index.$extension';
}

/// التحقق المحلي قبل إرسال الطلب — الخادم يتحقق مجدداً ويرفض بنفس الأكواد.
bool isValidRevisionPrice(double? newPrice, double currentPrice) {
  return newPrice != null && newPrice > 0 && newPrice != currentPrice;
}

bool isValidRevisionReason(String reason) => reason.trim().length >= 3;

/// بُناة معاملات «سبب رفض العرض».
///
/// Must match the exact PostgREST argument names of the SECURITY DEFINER
/// function (PostgREST resolves RPC by name + argument names, so a wrong key
/// fails with `PGRST202`).
///
/// Live signature:
///   record_offer_rejection(p_order_id uuid, p_kind text,
///                          p_reason_code text, p_note text) → void
library;

/// أكواد أسباب الرفض المقبولة خادميًا (نفس قائمة القيد في القاعدة).
const Set<String> offerRejectionReasonCodes = <String>{
  'price_high',
  'ratings_low',
  'duration_long',
  'distance_far',
  'other',
};

/// [kind] = 'offer' لرفض عرض السعر الأول، أو 'revision' لرفض تعديل السعر
/// بعد الكشف. السبب اختياري تمامًا: بلا سبب تُرسَل قيم null ولا يُسجَّل صف.
Map<String, dynamic> buildRecordOfferRejectionParams({
  required String orderId,
  required String kind,
  String? reasonCode,
  String? note,
}) {
  final trimmedNote = (note ?? '').trim();
  return <String, dynamic>{
    'p_order_id': orderId,
    'p_kind': kind,
    'p_reason_code': (reasonCode == null || reasonCode.isEmpty)
        ? null
        : reasonCode,
    'p_note': trimmedNote.isEmpty ? null : trimmedNote,
  };
}

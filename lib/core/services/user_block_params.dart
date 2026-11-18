/// معاملات استدعاء الحظر بين المستخدمين.
///
/// التوقيع الحي (مُطبَّق في القاعدة):
/// - `block_user(p_target uuid, p_reason_code text default null,
///   p_reason_text text default null) → void`
///
/// السبب اختياري؛ الحظر نفسه حق حماية ولا نمنعه على مستخدم ما عنده وصف.
/// لما يُرسَل سبب لازم يكون من [blockReasonCodes] وإلا الخادم يرفضه
/// بـ `INVALID_BLOCK_REASON`.
library;

const Set<String> blockReasonCodes = {
  'behavior',
  'no_show',
  'price_dispute',
  'quality',
  'spam',
  'safety',
  'other',
};

/// أقصى طول لنص السبب — نفس حدّ القيد `user_blocks_reason_text_len`.
const int blockReasonTextMaxLength = 300;

Map<String, dynamic> buildBlockUserParams({
  required String targetId,
  String? reasonCode,
  String? reasonText,
}) {
  final code = reasonCode?.trim();
  final text = reasonText?.trim();
  return {
    'p_target': targetId,
    'p_reason_code': (code == null || code.isEmpty) ? null : code,
    'p_reason_text': (text == null || text.isEmpty) ? null : text,
  };
}

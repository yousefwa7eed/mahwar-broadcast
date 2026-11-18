/// معاملات التجميد/الحذف النهائي للحساب.
///
/// السبب اختياري في الحالتين، والفئات هنا هي **نفس** ما يقبله الخادم:
/// قيد `profiles_frozen_reason_code_check` و
/// `account_deletion_feedback_reason_code_check` (هجرة 2026-11-18).
library;

const Set<String> accountExitReasonCodes = {
  'not_using',
  'too_expensive',
  'bad_experience',
  'privacy',
  'duplicate',
  'other',
};

/// أقصى طول لنص السبب — نفس حدّ قيد الخادم.
const int accountExitReasonTextMaxLength = 300;

/// جسم الطلب الذي يقرأه `freeze-account` و`delete-account` (مفتاح `otp`
/// نفسه في الاثنين، والسبب يُهمَل لو غير معروف — الخادم يتعامل مع الفئة).
Map<String, dynamic> buildAccountExitBody({
  required String otp,
  String? reasonCode,
  String? reasonText,
}) {
  final code = reasonCode?.trim();
  final text = reasonText?.trim();
  return {
    'otp': otp,
    'reason_code': (code == null || code.isEmpty) ? null : code,
    'reason_text': (text == null || text.isEmpty) ? null : text,
  };
}

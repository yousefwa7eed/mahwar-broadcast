/// قاعدة «هل إشارة الإبطال تخصّ الجلسة الحالية؟» في مكان واحد قابل للاختبار.
///
/// `profiles.session_revoked_at` يُضبط لحظة الحظر الأدمن ولا يُصفَّر تلقائيًا عند
/// انتهاء حظر مؤقت (العمود يبقى بقيمته القديمة). الحكم القديم كان «القيمة غير
/// فارغة = الجلسة ملغاة»، فكل من انتهت مدة حظره يدخل ثم يُطرد خلال ثوانٍ إلى
/// الأبد — قبل أن تحمّل شاشة الملف بياناتها حتى.
///
/// القاعدة الصحيحة: الإشارة تُبطل **الجلسات التي بدأت قبلها فقط**. أي جلسة
/// أُنشئت بعدها شرعية بالضرورة (GoTrue لا يمنح جلسة وأمام المستخدم حظر سارٍ)،
/// سواء رُفع الحظر يدويًا أو انتهت مدته تلقائيًا.
///
/// المقارنة بين زمنين كلاهما من ساعة الخادم (زمن الإشارة مقابل `iat` التوكن —
/// أو `last_sign_in_at` احتياطًا) فلا تؤثر ساعة الجهاز إطلاقًا.
library;

/// تُرجع `true` عندما تكون إشارة [revokedAtRaw] (قيمة العمود كما قرأها العميل)
/// أحدث من بداية الجلسة الحالية [sessionIssuedAt]، أي أن الجلسة أُنشئت قبل
/// الإبطال ويجب إنهاؤها.
///
/// عند تعذّر تحديد أحد الزمنين نُبطل احتياطيًا (fail closed) — نفس سلوك النسخة
/// السابقة — لأن غياب المرجع نادر ومقصود منه ألا تُترك جلسة محظورة حيّة.
bool isRevocationSignalForSession(
  Object? revokedAtRaw,
  DateTime? sessionIssuedAt,
) {
  if (revokedAtRaw == null) return false;
  final revokedAt = revokedAtRaw is String
      ? DateTime.tryParse(revokedAtRaw)
      : null;
  if (revokedAt == null) return true;
  if (sessionIssuedAt == null) return true;
  return revokedAt.toUtc().isAfter(sessionIssuedAt.toUtc());
}

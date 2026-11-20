import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/account_exit_params.dart';
import '../auth/auth_service.dart';
import '../constants/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../services/app_messenger.dart';
import 'delete_account_dialog.dart';
import 'reason_choice_sheet.dart';

/// ماذا حدث للحساب بعد تدفق «قبل ما تمشي».
enum AccountExitOutcome { frozen, deleted }

/// تدفق الخروج من الحساب: ورقة «قبل ما تمشي» → (فحص طلب شغّال) → سبب اختياري
/// → رمز تحقق. التجميد هو الخيار الأساسي، والحذف النهائي خيار ثانوي باهت —
/// لكنه متاح فعلًا (شرط App Store / Google Play).
///
/// ترجع `null` لو المستخدم تراجع في أي خطوة، أو [AccountExitOutcome].
Future<AccountExitOutcome?> showAccountExitFlow(
  BuildContext context, {
  required AuthService authService,
}) async {
  final choice = await showAccountExitSheet(context);
  if (choice == null || !context.mounted) return null;

  if (choice == AccountExitMode.freeze) {
    final hasActive = await _hasActiveOrder();
    if (!context.mounted) return null;
    if (hasActive) {
      // رفض لبِق قبل أي خطوة: نبلّغه من غير ما نستهلك رمز تحقق ولا نفتح سبب.
      AppMessenger.showToast(
        context,
        AppLocalizations.of(context)?.freezeBlockedBody ??
            'عندك طلب لسه مخلصش — خلّصه الأول وبعدها تقدر تجمّد حسابك في أي وقت.',
      );
      return null;
    }
  }

  final reason = await showAccountExitReasonSheet(context, mode: choice);
  if (reason == null || !context.mounted) return null;

  final done = await showAccountExitOtpDialog(
    context,
    authService: authService,
    mode: choice,
    reasonCode: reason.code,
    reasonText: reason.text,
  );
  if (done != true) return null;
  return choice == AccountExitMode.freeze
      ? AccountExitOutcome.frozen
      : AccountExitOutcome.deleted;
}

/// هل للجلسة الحالية طلب شغّال (قيد الانتظار أو مؤكَّد)؟ قراءة فقط — الحارس
/// النهائي على الخادم داخل `freeze_account`، وهذا الفحص لتوفير رمز تحقق
/// ورسالة لبقة قبل أي خطوة.
Future<bool> _hasActiveOrder() async {
  final auth = Supabase.instance.client.auth;
  final uid = auth.currentUser?.id;
  if (uid == null) return false;
  try {
    final rows = await Supabase.instance.client
        .from('orders')
        .select('id')
        .or('car_owner_id.eq.$uid,provider_id.eq.$uid')
        .inFilter('status', ['pending', 'confirmed'])
        .limit(1);
    return rows.isNotEmpty;
  } catch (_) {
    // فشل الفحص لا يحجب — الخادم يرفض التجميد بنفس الشرط لو لزم.
    return false;
  }
}

/// ورقة «إدارة الحساب»: صفحة أحادية اللون (أبيض/أسود/رمادي) — التجميد خيار
/// أساسي ببطاقة معكوسة اللون، والحذف النهائي بند رمادي هادئ مفصول بخط رفيع.
/// النص قصير ومحايد: يشرح الخيارين بلا إلحاح ولا تهويل.
Future<AccountExitMode?> showAccountExitSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary =
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  final secondary =
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
  final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
  // البطاقة الأساسية معكوسة اللون: أسود على أبيض في الفاتح، وأبيض على أسود
  // في الداكن — تباين واحد قوي يشدّ العين دون أي لون أو ظل ملوّن.
  final actionBg = isDark ? Colors.white : AppColors.lightTextPrimary;
  final actionFg = isDark ? AppColors.darkBackground : Colors.white;

  return showModalBottomSheet<AccountExitMode>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (sheetContext) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: secondary.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n?.accountExitTitle ?? 'إدارة الحساب',
                            style: TextStyle(
                              fontFamily: 'Zain',
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              height: 1.2,
                              color: primary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n?.accountExitBody ??
                                'اختار الطريقة اللي تناسبك.',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12.5,
                              height: 1.6,
                              color: secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => Navigator.of(
                      sheetContext,
                    ).pop(AccountExitMode.freeze),
                    child: Ink(
                      decoration: BoxDecoration(
                        color: actionBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: actionFg.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.pause_rounded,
                                size: 22,
                                color: actionFg,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n?.accountExitFreezeTitle ??
                                        'تجميد مؤقت',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: actionFg,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    l10n?.accountExitFreezeSubtitle ??
                                        'بياناتك وتقييماتك تفضل زي ما هي، وترجع في أي وقت.',
                                    style: TextStyle(
                                      fontFamily: 'Cairo',
                                      fontSize: 11.5,
                                      height: 1.55,
                                      color: actionFg.withValues(alpha: 0.72),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: actionFg.withValues(alpha: 0.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Divider(height: 1, thickness: 1, color: border),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(
                      sheetContext,
                    ).pop(AccountExitMode.delete),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 16,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: secondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n?.accountExitDeleteTitle ??
                                  'حذف الحساب نهائيًا',
                              style: TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(
                    l10n?.accountExitCancel ?? 'إلغاء',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// ورقة السبب الاختياري — نفس الأسباب في التجميد والحذف (قائمة الخادم).
Future<ReasonChoice?> showAccountExitReasonSheet(
  BuildContext context, {
  required AccountExitMode mode,
}) {
  final l10n = AppLocalizations.of(context);
  final labels = <String, String>{
    'not_using': l10n?.accountReasonNotUsing ?? 'لم أعد أحتاج الخدمة',
    'too_expensive': l10n?.accountReasonTooExpensive ?? 'الأسعار مرتفعة',
    'bad_experience': l10n?.accountReasonBadExperience ?? 'تجربة غير مرضية',
    'privacy': l10n?.accountReasonPrivacy ?? 'مخاوف على الخصوصية',
    'duplicate': l10n?.accountReasonDuplicate ?? 'لدي حساب آخر',
    'other': l10n?.accountReasonOther ?? 'سبب آخر',
  };
  assert(
    labels.keys.toSet().containsAll(accountExitReasonCodes),
    'كل أكواد سبب الخروج لازم يكون لها تسمية عربية',
  );

  // التجميد أحادي اللون (أبيض/أسود/رمادي): البطاقة الأساسية معكوسة اللون
  // أساسها أسود في الفاتح وأبيض في الداكن — بلا أي لون.
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final isFreeze = mode == AccountExitMode.freeze;

  return showReasonChoiceSheet(
    context,
    title: isFreeze
        ? (l10n?.accountReasonFreezeTitle ?? 'قبل التجميد')
        : (l10n?.accountReasonDeleteTitle ?? 'قبل الحذف النهائي'),
    subtitle: isFreeze
        ? (l10n?.accountReasonFreezeSubtitle ??
            'السبب اختياري ويوصل إدارة محور فقط.')
        : (l10n?.accountReasonDeleteSubtitle ??
            'السبب اختياري ويوصل إدارة محور فقط. الحذف نهائي.'),
    prompt: l10n?.accountReasonPrompt ?? 'السبب (اختياري)',
    reasonLabels: labels,
    confirmLabel: isFreeze
        ? (l10n?.accountExitFreezeCta ?? 'جمّد حسابي')
        : (l10n?.accountExitDeleteCta ?? 'متابعة الحذف'),
    cancelLabel: l10n?.cancelAction ?? 'تراجع',
    noteLabel: l10n?.accountReasonNoteLabel ?? 'ملاحظة (اختياري)',
    noteHint: l10n?.accountReasonNoteHint ?? 'اكتب ملاحظتك باختصار.',
    maxNoteLength: accountExitReasonTextMaxLength,
    icon: isFreeze
        ? Icons.pause_circle_outline_rounded
        : Icons.delete_outline_rounded,
    confirmColor: isFreeze
        ? (isDark ? Colors.white : AppColors.lightTextPrimary)
        : AppColors.error,
    confirmForeground: isFreeze && isDark
        ? AppColors.darkBackground
        : Colors.white,
  );
}

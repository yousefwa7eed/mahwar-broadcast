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

/// ورقة «قبل ما تمشي»: التجميد أساسي، الحذف النهائي ثانوي.
Future<AccountExitMode?> showAccountExitSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary =
      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
  final secondary =
      isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

  return showModalBottomSheet<AccountExitMode>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: secondary.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n?.accountExitTitle ?? 'قبل ما تمشي',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n?.accountExitBody ??
                    'مش لازم تحذف حسابك عشان تاخد بريك. جمّده بدل ما تحذفه، وارجع في أي وقت بنفس الرقم.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13,
                  height: 1.6,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 18),
              // التجميد: الزر الأساسي.
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () =>
                      Navigator.of(sheetContext).pop(AccountExitMode.freeze),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.orangePrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.pause_circle_outline_rounded, size: 20),
                  label: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n?.accountExitFreezeTitle ?? 'جمّد حسابي مؤقتًا',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n?.accountExitFreezeSubtitle ??
                            'كل بياناتك وتقييماتك وتاريخك تفضل زي ما هي، ومش هتظهر في القوائم لحد ما ترجع.',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11.5,
                          height: 1.5,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // الحذف: نص صغير باهت — ثانوي لكنه موجود.
              Center(
                child: TextButton(
                  onPressed: () =>
                      Navigator.of(sheetContext).pop(AccountExitMode.delete),
                  child: Text(
                    l10n?.accountExitDeleteTitle ??
                        'أو احذف الحساب نهائيًا',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(
                    l10n?.accountExitCancel ?? 'رجعت في كلامي',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: secondary,
                    ),
                  ),
                ),
              ),
            ],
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
    'not_using': l10n?.accountReasonNotUsing ?? 'مش محتاج الخدمة دلوقتي',
    'too_expensive': l10n?.accountReasonTooExpensive ?? 'الأسعار غالية',
    'bad_experience':
        l10n?.accountReasonBadExperience ?? 'تجربة سيئة مع الخدمة',
    'privacy': l10n?.accountReasonPrivacy ?? 'قلق على خصوصية بياناتي',
    'duplicate': l10n?.accountReasonDuplicate ?? 'عندي حساب تاني',
    'other': l10n?.accountReasonOther ?? 'سبب آخر',
  };
  assert(
    labels.keys.toSet().containsAll(accountExitReasonCodes),
    'كل أكواد سبب الخروج لازم يكون لها تسمية عربية',
  );

  return showReasonChoiceSheet(
    context,
    title: mode == AccountExitMode.freeze
        ? (l10n?.accountReasonFreezeTitle ?? 'قبل التجميد')
        : (l10n?.accountReasonDeleteTitle ?? 'قبل الحذف النهائي'),
    subtitle: mode == AccountExitMode.freeze
        ? (l10n?.accountReasonFreezeSubtitle ??
            'تقدر تجمّد من غير ما تقول السبب. لو حبيت تشاركه، بيوصل إدارة محور بس ومش بيأثر على أي حاجة.')
        : (l10n?.accountReasonDeleteSubtitle ??
            'السبب اختياري وبيوصل إدارة محور بس — وفاهم إن الحذف نهائي وبيتمسح كل حاجة.'),
    prompt: l10n?.accountReasonPrompt ?? 'إيه اللي خلّاك تعمل كده؟ (اختياري)',
    reasonLabels: labels,
    confirmLabel: mode == AccountExitMode.freeze
        ? (l10n?.accountExitFreezeCta ?? 'جمّد حسابي')
        : (l10n?.accountExitDeleteCta ?? 'متابعة الحذف'),
    cancelLabel: l10n?.cancelAction ?? 'تراجع',
    noteLabel: l10n?.accountReasonNoteLabel ?? 'تفاصيل إضافية (اختياري)',
    noteHint:
        l10n?.accountReasonNoteHint ??
        'أي حاجة تحب تقولها عن تجربتك مع محور.',
    maxNoteLength: accountExitReasonTextMaxLength,
    icon: mode == AccountExitMode.freeze
        ? Icons.pause_circle_outline_rounded
        : Icons.delete_outline_rounded,
    confirmColor:
        mode == AccountExitMode.freeze ? AppColors.orangePrimary : AppColors.error,
  );
}

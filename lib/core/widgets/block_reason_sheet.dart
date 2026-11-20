import 'package:flutter/material.dart';

import '../services/user_block_params.dart';
import '../../l10n/app_localizations.dart';
import 'reason_choice_sheet.dart';

/// ورقة تأكيد الحظر مع سبب اختياري.
///
/// ترجع `null` لو المستخدم تراجع، أو [ReasonChoice] (فاضي لو ما اختارش
/// سبب) لو قرر يكمل. الحظر بيتم في الشاشة المستدعية عبر `block_user`.
Future<ReasonChoice?> showBlockReasonSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final labels = <String, String>{
    'behavior': l10n?.blockReasonBehavior ?? 'تعامل غير لائق',
    'no_show': l10n?.blockReasonNoShow ?? 'عدم الالتزام بالمواعيد',
    'price_dispute': l10n?.blockReasonPriceDispute ?? 'سعر مختلف عن المتفق عليه',
    'quality': l10n?.blockReasonQuality ?? 'جودة غير مرضية',
    'spam': l10n?.blockReasonSpam ?? 'رسائل متكررة أو إزعاج',
    'safety': l10n?.blockReasonSafety ?? 'خطر على السلامة',
    'other': l10n?.blockReasonOther ?? 'سبب آخر',
  };
  assert(
    labels.keys.toSet().containsAll(blockReasonCodes),
    'كل أكواد السبب لازم يكون لها تسمية عربية',
  );

  return showReasonChoiceSheet(
    context,
    title: l10n?.blockReasonTitle ?? 'حظر المزوّد',
    subtitle:
        l10n?.blockReasonSubtitle ??
        'هيختفي المزوّد من القوائم والخريطة. السبب اختياري ويوصل الإدارة فقط.',
    prompt: l10n?.blockReasonPrompt ?? 'السبب (اختياري)',
    reasonLabels: labels,
    confirmLabel: l10n?.blockReasonConfirm ?? 'حظر المزوّد',
    cancelLabel: l10n?.blockReasonCancel ?? 'إلغاء',
    noteLabel: l10n?.blockReasonNoteLabel ?? 'ملاحظة (اختياري)',
    noteHint: l10n?.blockReasonNoteHint ?? 'اكتب ملاحظتك باختصار.',
    maxNoteLength: blockReasonTextMaxLength,
    icon: Icons.block_rounded,
  );
}

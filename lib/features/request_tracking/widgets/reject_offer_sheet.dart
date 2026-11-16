import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';

/// نتيجة ورقة الرفض: سبب اختياري (كود) وملاحظة حرة قد تكون فارغة.
/// `null` تعني أن المستخدم أغلق الورقة بلا رفض.
class RejectOfferSelection {
  const RejectOfferSelection({this.reasonCode, this.note = ''});

  final String? reasonCode;
  final String note;

  bool get hasReason =>
      (reasonCode != null && reasonCode!.isNotEmpty) || note.trim().isNotEmpty;
}

/// ورقة سبب الرفض (اختياري) — تُفتح قبل رفض عرض السعر أو تعديله.
///
/// السبب لا يُمنع الرفض ولا يؤخّره: زر «رفض بدون سبب» يغلقها بقرار فوري،
/// والسبب يُرسَل خادميًا بنداء منفصل بعد نجاح الرفض (عقد الـ RPC القائم لا
/// يتغيّر).
Future<RejectOfferSelection?> showRejectOfferSheet(
  BuildContext context, {
  required String title,
  required String body,
}) {
  return showModalBottomSheet<RejectOfferSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RejectOfferSheet(title: title, body: body),
  );
}

class RejectOfferSheet extends StatefulWidget {
  final String title;
  final String body;

  const RejectOfferSheet({
    super.key,
    required this.title,
    required this.body,
  });

  @override
  State<RejectOfferSheet> createState() => _RejectOfferSheetState();
}

class _RejectOfferSheetState extends State<RejectOfferSheet> {
  static const List<String> _codes = <String>[
    'price_high',
    'ratings_low',
    'duration_long',
    'distance_far',
    'other',
  ];
  static const int _maxNote = 300;

  final _noteController = TextEditingController();
  String? _selected;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String _label(String code, AppLocalizations? l10n) {
    switch (code) {
      case 'price_high':
        return l10n?.rejectReasonPriceHigh ?? 'السعر غالي';
      case 'ratings_low':
        return l10n?.rejectReasonRatingsLow ?? 'تقييمات المزوّد قليلة';
      case 'duration_long':
        return l10n?.rejectReasonDurationLong ?? 'المدة طويلة';
      case 'distance_far':
        return l10n?.rejectReasonDistanceFar ?? 'المسافة بعيدة';
      default:
        return l10n?.rejectReasonOther ?? 'سبب آخر';
    }
  }

  void _confirm() {
    Navigator.of(context).pop(
      RejectOfferSelection(
        reasonCode: _selected,
        note: _noteController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.block_rounded,
                        color: AppColors.error,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          fontFamily: 'Zain',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: textSecondary),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  widget.body,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    height: 1.6,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n?.rejectReasonLabel ?? 'سبب الرفض (اختياري)',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _codes.map((code) {
                    final selected = _selected == code;
                    return ChoiceChip(
                      label: Text(
                        _label(code, l10n),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: selected ? Colors.white : textPrimary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: AppColors.error,
                      backgroundColor: isDark
                          ? AppColors.darkCard
                          : AppColors.lightSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: selected
                              ? AppColors.error
                              : (isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder),
                        ),
                      ),
                      onSelected: (_) => setState(() {
                        _selected = selected ? null : code;
                      }),
                    );
                  }).toList(growable: false),
                ),
                if (_selected == 'other') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteController,
                    maxLength: _maxNote,
                    maxLines: 3,
                    minLines: 2,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      color: textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText:
                          l10n?.rejectReasonNoteHint ?? 'اكتب سببك بكلماتك…',
                      hintStyle: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        color: textSecondary.withValues(alpha: 0.8),
                      ),
                      filled: true,
                      fillColor: isDark
                          ? AppColors.darkCard
                          : AppColors.lightBackground,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  l10n?.rejectReasonOptionalHint ??
                      'السبب اختياري — بيساعد المزوّد يفهم قرارك ويطوّر عرضه.',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 11.5,
                    height: 1.5,
                    color: textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _selected == null ? null : _confirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.error.withValues(
                        alpha: 0.35,
                      ),
                      disabledForegroundColor: Colors.white70,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      l10n?.rejectReasonConfirm ?? 'تأكيد الرفض',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(const RejectOfferSelection()),
                    style: TextButton.styleFrom(
                      foregroundColor: textSecondary,
                    ),
                    child: Text(
                      l10n?.rejectReasonSkip ?? 'رفض بدون سبب',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

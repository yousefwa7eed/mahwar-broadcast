import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/errors/rpc_error_translator.dart';
import '../../../core/widgets/success_moment_overlay.dart';
import '../../../l10n/app_localizations.dart';
import '../provider_profile_params.dart';

/// إبلاغ عن تعليق منشور على ملف مزوّد.
///
/// البلاغ يصل لإدارة محور فقط — صاحب التعليق والمزوّد لا يعرفان به، والإدارة
/// هي التي تقرر: تجاهل، حذف التعليق، تحذير، أو حظر.
Future<bool?> showReviewReportSheet(
  BuildContext context, {
  required String ratingId,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReviewReportSheet(ratingId: ratingId),
  );
}

class ReviewReportSheet extends StatefulWidget {
  final String ratingId;

  const ReviewReportSheet({super.key, required this.ratingId});

  @override
  State<ReviewReportSheet> createState() => _ReviewReportSheetState();
}

class _ReviewReportSheetState extends State<ReviewReportSheet> {
  final _noteController = TextEditingController();

  String _reason = 'abuse';
  bool _isSending = false;
  String? _error;

  static const int _maxNote = 500;

  static const List<String> _reasons = [
    'abuse',
    'spam',
    'false_info',
    'contact_info',
    'other',
  ];

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String _reasonLabel(String value, AppLocalizations? l10n) {
    switch (value) {
      case 'abuse':
        return l10n?.reviewReasonAbuse ?? 'سب أو إهانة';
      case 'spam':
        return l10n?.reviewReasonSpam ?? 'إعلان أو تكرار';
      case 'false_info':
        return l10n?.reviewReasonFalseInfo ?? 'معلومات مضلّلة';
      case 'contact_info':
        return l10n?.reviewReasonContactInfo ?? 'مشاركة رقم أو رابط تواصل';
      default:
        return l10n?.reviewReasonOther ?? 'سبب آخر';
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final note = _noteController.text.trim();

    FocusScope.of(context).unfocus();
    setState(() {
      _isSending = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.rpc(
        'submit_review_report',
        params: buildSubmitReviewReportParams(
          ratingId: widget.ratingId,
          reason: _reason,
          body: note.isEmpty ? null : note,
        ),
      );
      if (!mounted) return;
      unawaited(
        SuccessMomentOverlay.show(
          context,
          title: l10n?.reviewReportSentTitle ?? 'وصلنا بلاغك',
          body:
              l10n?.reviewReportSentBody ??
              'هنراجع التعليق بهدوء، والقرار هيبان في أقرب وقت. صاحب التعليق مش هيعرف مين بلّغ.',
          icon: Icons.mark_email_read_rounded,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = RpcErrorTranslator.translate(e, l10n);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: AbsorbPointer(
        absorbing: _isSending,
        child: AnimatedOpacity(
          opacity: _isSending ? 0.6 : 1,
          duration: const Duration(milliseconds: 160),
          child: Container(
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
                          Icons.flag_outlined,
                          color: AppColors.error,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n?.reviewReportTitle ?? 'الإبلاغ عن تعليق',
                          style: TextStyle(
                            fontFamily: 'Zain',
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: secondary),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n?.reviewReportSubtitle ??
                        'بلاغك يصل لإدارة محور فقط. صاحب التعليق والمزوّد مش هيعرفوا بيه، والإدارة هي اللي تقرر.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.6,
                      color: secondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n?.reviewReportReasonLabel ?? 'سبب الإبلاغ',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _reasons.map((value) {
                      final selected = _reason == value;
                      return ChoiceChip(
                        label: Text(
                          _reasonLabel(value, l10n),
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12,
                            fontWeight:
                                selected ? FontWeight.bold : FontWeight.normal,
                            color: selected ? Colors.white : primary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: AppColors.error,
                        backgroundColor:
                            isDark ? AppColors.darkCard : AppColors.lightSurface,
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
                        onSelected: _isSending
                            ? null
                            : (val) {
                                if (val) setState(() => _reason = value);
                              },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _noteController,
                    enabled: !_isSending,
                    maxLength: _maxNote,
                    minLines: 2,
                    maxLines: 4,
                    inputFormatters: [LengthLimitingTextInputFormatter(_maxNote)],
                    decoration: InputDecoration(
                      labelText:
                          l10n?.reviewReportNoteLabel ?? 'تفاصيل إضافية (اختياري)',
                      hintText: l10n?.reviewReportNoteHint ??
                          'مثال: التعليق فيه رقم واتساب لدعوة العملاء للتواصل خارج التطبيق.',
                      hintMaxLines: 2,
                      counterText: '',
                      alignLabelWithHint: true,
                      filled: true,
                      fillColor:
                          isDark ? AppColors.darkCard : AppColors.lightSurface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: AppColors.error, width: 1.4),
                      ),
                    ),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 13,
                      height: 1.6,
                      color: primary,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isSending ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              l10n?.reviewReportSubmit ?? 'إرسال البلاغ',
                              style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

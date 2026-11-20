import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';

/// نتيجة ورقة سبب اختياري: السبب ليس شرطًا لأي إجراء، مجرد بيانات للإدارة.
class ReasonChoice {
  const ReasonChoice({this.code, this.text});

  final String? code;
  final String? text;
}

/// ورقة سبب عامة: عنوان + شرح + فئات قابلة للاختيار (والضغط على المختار
/// يشيله) + ملاحظة حرة محدودة. تُرجع `null` عند التراجع، أو [ReasonChoice]
/// (بلا كود لو المستخدم ما اختارش) عند المتابعة.
Future<ReasonChoice?> showReasonChoiceSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String prompt,
  required Map<String, String> reasonLabels,
  required String confirmLabel,
  String cancelLabel = 'إلغاء',
  String noteLabel = 'تفاصيل إضافية (اختياري)',
  String noteHint = '',
  int maxNoteLength = 300,
  IconData icon = Icons.info_outline_rounded,
  Color confirmColor = AppColors.error,
  Color confirmForeground = Colors.white,
}) {
  return showModalBottomSheet<ReasonChoice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReasonChoiceSheet(
      title: title,
      subtitle: subtitle,
      prompt: prompt,
      reasonLabels: reasonLabels,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      noteLabel: noteLabel,
      noteHint: noteHint,
      maxNoteLength: maxNoteLength,
      icon: icon,
      confirmColor: confirmColor,
      confirmForeground: confirmForeground,
    ),
  );
}

class ReasonChoiceSheet extends StatefulWidget {
  const ReasonChoiceSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.prompt,
    required this.reasonLabels,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.noteLabel,
    required this.noteHint,
    required this.maxNoteLength,
    required this.icon,
    required this.confirmColor,
    required this.confirmForeground,
  });

  final String title;
  final String subtitle;
  final String prompt;
  final Map<String, String> reasonLabels;
  final String confirmLabel;
  final String cancelLabel;
  final String noteLabel;
  final String noteHint;
  final int maxNoteLength;
  final IconData icon;
  final Color confirmColor;

  /// لون نص الزر والشريحة المختارة فوق [confirmColor] — يُعكس للأسود على
  /// الأبيض في الوضع الداكن حين تكون البطاقة أحادية اللون.
  final Color confirmForeground;

  @override
  State<ReasonChoiceSheet> createState() => _ReasonChoiceSheetState();
}

class _ReasonChoiceSheetState extends State<ReasonChoiceSheet> {
  final _noteController = TextEditingController();

  String? _code;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _noteController.text.trim();
    Navigator.of(context).pop(
      ReasonChoice(code: _code, text: text.isEmpty ? null : text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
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
                        color: widget.confirmColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        widget.icon,
                        color: widget.confirmColor,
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
                  widget.subtitle,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    height: 1.6,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  widget.prompt,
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
                  children: widget.reasonLabels.entries.map((entry) {
                    final selected = _code == entry.key;
                    return ChoiceChip(
                      label: Text(
                        entry.value,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                          color: selected
                              ? widget.confirmForeground
                              : primary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: widget.confirmColor,
                      backgroundColor:
                          isDark ? AppColors.darkCard : AppColors.lightSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: selected
                              ? widget.confirmColor
                              : (isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder),
                        ),
                      ),
                      // الضغط على السبب المختار يشيله — السبب مش إجباري.
                      onSelected: (val) =>
                          setState(() => _code = val ? entry.key : null),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _noteController,
                  maxLength: widget.maxNoteLength,
                  minLines: 2,
                  maxLines: 4,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(widget.maxNoteLength),
                  ],
                  decoration: InputDecoration(
                    labelText: widget.noteLabel,
                    hintText: widget.noteHint.isEmpty ? null : widget.noteHint,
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
                          BorderSide(color: widget.confirmColor, width: 1.4),
                    ),
                  ),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13,
                    height: 1.6,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.confirmColor,
                      foregroundColor: widget.confirmForeground,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      widget.confirmLabel,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      widget.cancelLabel,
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
        ),
      ),
    );
  }
}

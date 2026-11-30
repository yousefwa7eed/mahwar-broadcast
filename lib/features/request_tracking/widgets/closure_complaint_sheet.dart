import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/report_categories.dart';
import '../../../l10n/app_localizations.dart';

typedef ClosureComplaintSelection = ({String category, String body});

/// شكوى العميل عند إغلاق الطلب — **إلزامية** بمجرد اختيار «عندي مشكلة»:
/// الطلب يُغلق فور الإرسال (على الخادم في `owner_confirm_order_completion`)،
/// والبلاغ يصل لإدارة محور فقط دون أن يعرف المزوّد بمحتواه.
Future<ClosureComplaintSelection?> showClosureComplaintSheet(
  BuildContext context,
) {
  return showModalBottomSheet<ClosureComplaintSelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ClosureComplaintSheet(),
  );
}

class ClosureComplaintSheet extends StatefulWidget {
  const ClosureComplaintSheet({super.key});

  @override
  State<ClosureComplaintSheet> createState() => _ClosureComplaintSheetState();
}

class _ClosureComplaintSheetState extends State<ClosureComplaintSheet> {
  final _bodyController = TextEditingController();

  String _category = 'other';
  String? _error;

  static const int _minBody = 10;
  static const int _maxBody = 1500;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context);
    final body = _bodyController.text.trim();
    if (body.length < _minBody) {
      setState(() {
        _error = l10n?.rpcErrorReportBodyTooShort ??
            'اكتب تفاصيل أوضح للمشكلة (10 أحرف على الأقل).';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop((category: _category, body: body));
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
                      l10n?.closureComplaintTitle ?? 'بلّغ عن المشكلة',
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
                l10n?.closureComplaintSubtitle ??
                    'الطلب هيتقفل بعد إرسال البلاغ، والبلاغ يوصل لإدارة محور فقط — المزوّد مش هيعرف بيه غير لما الإدارة تتأكد.',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  height: 1.6,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                l10n?.reportCategoryLabel ?? 'نوع المشكلة',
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
                children: orderReportCategories.map((value) {
                  final selected = _category == value;
                  return ChoiceChip(
                    label: Text(
                      reportCategoryLabel(value, l10n),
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
                    onSelected: (val) {
                      if (val) setState(() => _category = value);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _bodyController,
                maxLength: _maxBody,
                minLines: 4,
                maxLines: 6,
                inputFormatters: [LengthLimitingTextInputFormatter(_maxBody)],
                decoration: InputDecoration(
                  labelText: l10n?.reportBodyLabel ?? 'اكتب ما حدث بالتفصيل',
                  hintText: l10n?.reportBodyHint ??
                      'مثال: المزوّد طلب مبلغ أكبر من السعر المتفق عليه عند الوصول.',
                  hintMaxLines: 2,
                  counterText: '',
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor:
                      isDark ? AppColors.darkCard : AppColors.lightSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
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
                const SizedBox(height: 8),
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
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n?.closureComplaintSubmit ?? 'إرسال البلاغ وإغلاق الطلب',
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
    );
  }
}

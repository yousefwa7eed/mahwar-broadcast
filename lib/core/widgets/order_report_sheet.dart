import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../errors/rpc_error_translator.dart';
import '../utils/report_categories.dart';
import 'success_moment_overlay.dart';

/// إبلاغ طرف عن مشكلة في طلب شارك فيه فعلاً.
/// البلاغ لا يصل للطرف الآخر نهائياً — يصل لإدارة محور فقط، والإدارة هي اللي
/// بتقرر تأكيده (ساعتها يوصل تحذير) أو تجاهله.
Future<bool?> showOrderReportSheet(
  BuildContext context, {
  required String orderId,
  String? reportContext,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        OrderReportSheet(orderId: orderId, reportContext: reportContext),
  );
}

class OrderReportSheet extends StatefulWidget {
  final String orderId;

  /// تصنيف سياق البلاغ على الخادم: 'closure_stall' لشكوى «تعليق الإغلاق»
  /// (المزوّد بعد ساعة بدون رد العميل). null = بلاغ عادي.
  final String? reportContext;

  const OrderReportSheet({
    super.key,
    required this.orderId,
    this.reportContext,
  });

  @override
  State<OrderReportSheet> createState() => _OrderReportSheetState();
}

class _OrderReportSheetState extends State<OrderReportSheet> {
  final _bodyController = TextEditingController();

  String _category = 'other';
  bool _isSending = false;
  String? _error;

  static const int _minBody = 10;
  static const int _maxBody = 1500;

  @override
  void dispose() {
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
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
    setState(() {
      _isSending = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.rpc(
        'submit_order_report',
        params: {
          'p_order_id': widget.orderId,
          'p_category': _category,
          'p_body': body,
          if (widget.reportContext != null)
            'p_context': widget.reportContext,
        },
      );
      if (!mounted) return;
      // البطاقة تُدرج في الـ root overlay قبل إغلاق الورقة، فتبقى ظاهرة
      // بعد اختفائها وتكمل المشهد ثانيتين.
      unawaited(
        SuccessMomentOverlay.show(
          context,
          title: l10n?.reportReceivedTitle ?? 'وصلتنا شكوتك',
          body:
              l10n?.reportReceivedBody ??
              'هنراجعها بهدوء ونبلغك بالنتيجة، ومش هيتم إبلاغ الطرف الآخر قبل التأكد منها.',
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
                        color: (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary)
                            .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildForm(isDark, l10n),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(bool isDark, AppLocalizations? l10n) {
    final categories = orderReportCategories;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                l10n?.reportSheetTitle ?? 'الإبلاغ عن مشكلة',
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                Icons.close_rounded,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n?.reportSheetSubtitle ??
              'بلاغك يصل لإدارة محور فقط. الطرف الآخر لا يعرف بيه إلا بعد ما الإدارة تراجع البلاغ وتتأكد منه.',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          l10n?.reportCategoryLabel ?? 'نوع المشكلة',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: categories.map((value) {
            final selected = _category == value;
            return ChoiceChip(
              label: Text(
                reportCategoryLabel(value, l10n),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected
                      ? Colors.white
                      : (isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary),
                ),
              ),
              selected: selected,
              selectedColor: AppColors.error,
              backgroundColor: isDark ? AppColors.darkCard : AppColors.lightSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: selected
                      ? AppColors.error
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              onSelected: _isSending
                  ? null
                  : (val) {
                      if (val) setState(() => _category = value);
                    },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _bodyController,
          enabled: !_isSending,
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
            fillColor: isDark ? AppColors.darkCard : AppColors.lightSurface,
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
              borderSide: const BorderSide(color: AppColors.error, width: 1.4),
            ),
          ),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 13,
            height: 1.6,
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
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
                    l10n?.reportSubmit ?? 'إرسال البلاغ',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

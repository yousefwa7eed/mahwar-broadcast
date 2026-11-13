import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// حاوية قائمة بنمط iOS «inset grouped»: كارت واحد كبير بحواف ناعمة يحتضن
/// صفوف القائمة بدل كارت مستقل لكل صف — فتظهر الصفحة ككتلة واحدة مرتّبة
/// بدل كومة بطاقات. الكارت ينمو مع محتواه داخل تمرير الصفحة، فلا يبقى فراغ
/// كبير حين تكون القائمة قصيرة.
class GroupedCard extends StatelessWidget {
  const GroupedCard({
    super.key,
    required this.children,
    this.header,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.dividerIndent = rowDividerIndent,
    this.dividerEndIndent = 16,
  });

  final List<Widget> children;

  /// عنوان القسم وزرّه (مثل «عرض الكل») أعلى الكارت — اختياري، فبعض الشاشات
  /// تحمل عنوانها في شريط التطبيق.
  final Widget? header;

  final EdgeInsetsGeometry margin;

  /// مسافة بداية/نهاية الفاصل بين الصفوف. النمط الافتراضي (72) يبدأ بعد أيقونة
  /// الصف؛ أما أقسام النماذج فتبدأ من نفس حشو الكارت (16).
  final double dividerIndent;
  final double dividerEndIndent;

  /// الفواصل تبدأ بعد الأيقونة وحشوها (16 + 44 + 12) فيبدو عمود النص وحده
  /// هو المقسّم — تفصيلة الـ iOS.
  static const double rowDividerIndent = 72;

  static const double radius = 22;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderColor),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (header != null) ...[
              header!,
              Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                endIndent: 16,
                color: borderColor,
              ),
            ],
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i < children.length - 1)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: dividerIndent,
                  endIndent: dividerEndIndent,
                  color: borderColor,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// عنوان القسم داخل [GroupedCard] مع إجراء اختياري على الطرف.
class GroupedSectionHeader extends StatelessWidget {
  const GroupedSectionHeader({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Zain',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
          ?action,        ],
      ),
    );
  }
}

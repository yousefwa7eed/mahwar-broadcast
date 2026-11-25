import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// بطاقة قسم موحّدة للوحة المؤسسة (نفس نمط بطاقات رئيسية السائق): خلفية
/// بطاقة، حواف ناعمة، وعنوان صغير بأيقونة.
class OrgSectionCard extends StatelessWidget {
  final bool isDark;
  final List<Widget> children;

  const OrgSectionCard({
    super.key,
    required this.isDark,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class OrgSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const OrgSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    final titleWidget = Row(
      children: [
        Icon(icon, size: 18, color: secondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: isArabic ? 'Cairo' : 'Poppins',
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: secondary,
            ),
          ),
        ),
      ],
    );

    if (trailing == null) return titleWidget;
    return Row(
      children: [
        Expanded(child: titleWidget),
        trailing!,
      ],
    );
  }
}

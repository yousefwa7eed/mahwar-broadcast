import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

/// ستايل موحّد لشاشات التسجيل — نفس لغة شاشة إنشاء حساب العميل:
/// كروت أقسام بحدود رقيقة، وحقول مملوءة بحدود برتقالية عند التركيز.
class SignupSectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool isDark;
  final bool isArabic;

  const SignupSectionCard({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    required this.isDark,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.orangePrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.orangePrimary, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: isArabic ? 'Zain' : 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

InputDecoration signupInputDecoration({
  required String label,
  required IconData icon,
  required bool isDark,
  String? hintText,
  String? helperText,
  Color? helperColor,
  Widget? suffixIcon,
}) {
  final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
  return InputDecoration(
    labelText: label,
    hintText: hintText,
    helperText: helperText,
    helperMaxLines: 2,
    helperStyle: helperColor == null
        ? null
        : TextStyle(color: helperColor, fontSize: 11),
    prefixIcon: Icon(icon, color: AppColors.orangePrimary),
    suffixIcon: suffixIcon,
    counterText: '',
    filled: true,
    fillColor: isDark ? const Color(0xFF1A1A1A) : Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.orangePrimary, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.error),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.error, width: 1.5),
    ),
  );
}

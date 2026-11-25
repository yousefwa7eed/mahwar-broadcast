import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

/// حقل وقت واحد في جدول ساعات العمل. يفصل العرض عن منطق الجدول حتى يُعاد
/// استخدامه في صف اليوم والجدول الموحّد.
class WorkingHoursTimeField extends StatelessWidget {
  final String label;
  final TimeOfDay? time;
  final bool isDark;
  final VoidCallback onTap;

  const WorkingHoursTimeField({
    super.key,
    required this.label,
    required this.time,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? AppColors.darkBorder
                : Colors.grey.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  time == null
                      ? '--:--'
                      : MaterialLocalizations.of(context).formatTimeOfDay(time!),
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: time == null
                        ? AppColors.error
                        : isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                  ),
                ),
                const Icon(
                  Icons.access_time_rounded,
                  size: 16,
                  color: AppColors.orangePrimary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

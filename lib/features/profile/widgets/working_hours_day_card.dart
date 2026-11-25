import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import 'working_hours_time_field.dart';

/// صف يوم واحد في جدول ساعات العمل: الاسم، حالة اليوم (اليوم/خاص/إجازة)،
/// مفتاح الإغلاق، ووقتا البداية والنهاية.
class WorkingHoursDayCard extends StatelessWidget {
  final String dayName;
  final bool isToday;
  final bool isClosed;
  final bool isUniform;
  final bool canRestore;
  final TimeOfDay? open;
  final TimeOfDay? close;
  final bool isDark;
  final AppLocalizations? l10n;
  final ValueChanged<bool> onClosedChanged;
  final VoidCallback onPickOpen;
  final VoidCallback onPickClose;
  final VoidCallback onRestore;

  const WorkingHoursDayCard({
    super.key,
    required this.dayName,
    required this.isToday,
    required this.isClosed,
    required this.isUniform,
    required this.canRestore,
    required this.open,
    required this.close,
    required this.isDark,
    required this.l10n,
    required this.onClosedChanged,
    required this.onPickOpen,
    required this.onPickClose,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday
              ? AppColors.orangePrimary
              : isDark
                  ? AppColors.darkBorder
                  : Colors.grey.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isToday)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: AppColors.orangePrimary.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n?.today ?? 'اليوم',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.orangePrimary,
                          ),
                        ),
                      ),
                    Flexible(
                      child: Text(
                        dayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  if (!isClosed && !isUniform)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: AppColors.orangePrimary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        l10n?.customLabel ?? 'خاص',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.orangePrimary,
                        ),
                      ),
                    ),
                  Text(
                    isClosed
                        ? (l10n?.dayOff ?? 'إجازة')
                        : (l10n?.available ?? 'متاح'),
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      color: isClosed ? AppColors.error : AppColors.success,
                    ),
                  ),
                  Switch(
                    value: isClosed,
                    activeTrackColor: AppColors.error,
                    onChanged: onClosedChanged,
                  ),
                ],
              ),
            ],
          ),
          if (!isClosed) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: WorkingHoursTimeField(
                    label: l10n?.openAt ?? 'بداية العمل',
                    time: open,
                    isDark: isDark,
                    onTap: onPickOpen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: WorkingHoursTimeField(
                    label: l10n?.closeAt ?? 'نهاية العمل',
                    time: close,
                    isDark: isDark,
                    onTap: onPickClose,
                  ),
                ),
              ],
            ),
            if (canRestore) ...[
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: onRestore,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: AppColors.orangePrimary,
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: Text(
                    l10n?.restoreUnifiedTime ?? 'استعادة الجدول الموحّد',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

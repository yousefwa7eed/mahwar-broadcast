import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../provider_map_appearance.dart';
import 'provider_map_sheet.dart';

/// علامة المزوّد على خريطة الخدمات: قرص الصورة بإطار بلون مجال الخدمة، نقطة
/// حالة أسفله، وشريحة اسم تحته مباشرة — فتُقرأ العلامة من الخريطة نفسها بدل
/// دوائر صامتة محتاجة فتح لكل مزوّد.
class ProviderMapPin extends StatelessWidget {
  const ProviderMapPin({
    super.key,
    required this.label,
    this.avatarId,
    this.avatarUrl,
    this.services = const [],
    this.isOnline = true,
    this.isBusy = false,
    this.prominence = MapPinProminence.balanced,
    this.onTap,
  });

  /// اسم الورشة أو اسم المزوّد — النص المقروء تحت العلامة.
  final String label;
  final String? avatarId;
  final String? avatarUrl;
  final List<String> services;
  final bool isOnline;
  final bool isBusy;

  /// تخصيص بصري محلي (معاينة إعدادات المزوّد)؛ الافتراضي للجميع.
  final MapPinProminence prominence;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.serviceAccent(
      services.isEmpty ? null : services.first,
    );
    final statusColor = isBusy
        ? const Color(0xFFF5A623)
        : isOnline
        ? AppColors.success
        : const Color(0xFF9E9E9E);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                if (prominence.glowAlpha > 0)
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: prominence.glowAlpha),
                      shape: BoxShape.circle,
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent,
                      width: prominence.ringWidth,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: prominence.shadowAlpha,
                        ),
                        blurRadius: prominence.shadowBlur,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: providerMapAvatarFace(
                        avatarId: avatarId,
                        avatarUrl: avatarUrl,
                        size: 42,
                      ),
                    ),
                  ),
                ),
                // نقطة الحالة: أخضر متاح، برتقالي مشغول بطلب، رمادي غير متصل.
                Positioned(
                  right: 4,
                  bottom: 4,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isDark ? AppColors.darkCard : Colors.white,
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Container(
            constraints: const BoxConstraints(maxWidth: 116),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

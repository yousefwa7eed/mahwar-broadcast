import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/profile_cubit.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/avatar_config.dart';
import '../../../core/widgets/profile_name_text.dart';
import '../../../core/widgets/ringing_bell_icon.dart';
import '../../../core/widgets/shimmer_box.dart';
import '../../../core/widgets/verified_badge.dart';
import '../../../l10n/app_localizations.dart';

/// رأس لوحة المزوّد: الصورة، عنوان اللوحة، الترحيب بالاسم، العنوان الحالي
/// والجرس — داخل بطاقة خلفية بنفس أسلوب رأس رئيسية العميل حتى تتشابه
/// الشاشتان.
class ProviderHomeHeader extends StatelessWidget {
  final String addressText;
  final bool isLocatingAddress;
  final VoidCallback onAddressTap;
  final int unreadNotifications;
  final VoidCallback onNotificationTap;

  /// مرّ على تسجيل المزوّد يومان — العلامة الزرقاء بجوار اسمه في الرأس.
  final bool isVerified;

  const ProviderHomeHeader({
    super.key,
    required this.addressText,
    required this.isLocatingAddress,
    required this.onAddressTap,
    required this.unreadNotifications,
    required this.onNotificationTap,
    this.isVerified = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profileState = context.watch<ProfileCubit>().state;
    final profile = profileState is ProfileLoaded ? profileState.profile : null;

    return Container(
      // مسافة البداية للصورة والنهاية لأيقونة الجرس متساويتان بصرياً
      // (الجرس له حشوة داخلية من IconButton)، بدل حشر الصورة في الحافة.
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 6, 12),
      decoration: BoxDecoration(
        // بطاقة بخلفية خفيفة على خلفية الصفحة — تميّز الرأس عن بقية الكروت.
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push('/profile/avatar?role=provider'),
            child: profile != null
                ? AvatarWidget(
                    avatarId: profile.avatarId,
                    role: 'provider',
                    size: 44,
                    photoUrl: profile.avatarUrl,
                  )
                : const ShimmerBox(width: 44, height: 44, borderRadius: 12),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n?.home ?? 'لوحة التحكم',
                  style: TextStyle(
                    fontFamily: 'Zain',
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  ),
                ),
                // أثناء تحميل الملف الشخصي نعرض شيمر مكان الاسم، ولا نعرض
                // نصاً مؤقتاً من user_metadata.
                Row(
                  children: [
                    Flexible(
                      child: ProfileNameText(
                        prefix: l10n?.welcomeUser ?? 'مرحباً',
                        emptyFallback: l10n?.serviceProvider ?? 'مقدم الخدمة',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                        skeletonWidth: 110,
                        skeletonHeight: 21,
                        // الترحيب يكفي فيه أول كلمتين مثل رأس رئيسية العميل.
                        nameWords: 2,
                      ),
                    ),
                    if (isVerified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(size: 15),
                    ],
                  ],
                ),
                if (addressText.isNotEmpty || isLocatingAddress) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onAddressTap,
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppColors.orangePrimary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            isLocatingAddress
                                ? (l10n?.locatingLocation ??
                                      'جاري تحديد الموقع...')
                                : addressText,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Stack(
            children: [
              IconButton(
                onPressed: onNotificationTap,
                icon: RingingBellIcon(
                  unreadCount: unreadNotifications,
                  size: 24,
                ),
              ),
              if (unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadNotifications > 9 ? '9+' : '$unreadNotifications',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

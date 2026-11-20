import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../models/notification_model.dart';
import '../services/server_clock.dart';
import 'notification_image.dart';

/// صف إشعار واحد بنمط iOS: أيقونة داخل مربّع ملوّن ناعم الحواف (بدل الدائرة)،
/// ثم العنوان والنص والوقت، ونقطة صغيرة على غير المقروء. صورة الإشعار — إن
/// وُجدت — تُعرض أعلى الصف بحواف ناعمة.
///
/// ودجت عرض فقط: النقر يقرره المستدعي، فكل السطوح تمرّ عبر
/// `openNotificationFromList` بنفس السلوك.
class NotificationListRow extends StatelessWidget {
  const NotificationListRow({
    super.key,
    required this.notification,
    required this.onTap,
    this.showImage = false,
  });

  final NotificationModel notification;
  final VoidCallback onTap;

  /// صورة الإشعار (broadcast بصور). مطفأة في القوائم المختصرة بالرئيسية
  /// لأنها تُضخّم الصف بلا داعٍ داخل كارت مجمّع.
  final bool showImage;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final title = notification.localizedTitle(l10n);
    final body = notification.localizedBody(l10n);
    final imageUrl = notification.imageUrl;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showImage && imageUrl != null) ...[
              NotificationImage(url: imageUrl, height: 150),
              const SizedBox(height: 12),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        notification.color.withValues(alpha: 0.18),
                        notification.color.withValues(alpha: 0.09),
                      ],
                    ),
                  ),
                  child: Icon(
                    notification.icon,
                    size: 21,
                    color: notification.color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Zain',
                          fontSize: 15.5,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                      if (body.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 12.5,
                            height: 1.4,
                            color: secondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Text(
                        notification.timeAgo(ServerClock.instance.now, l10n),
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 11,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 7,
                  height: 12,
                  // النقطة تظهر وتختفي سريعاً وناعماً عند تغيّر حالة القراءة
                  // (تمييز الكل أو فتح إشعار من جهاز آخر).
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                    child: notification.isRead
                        ? const SizedBox.shrink(key: ValueKey<bool>(true))
                        : Container(
                            key: const ValueKey<bool>(false),
                            width: 7,
                            height: 7,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: BoxDecoration(
                              color: notification.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

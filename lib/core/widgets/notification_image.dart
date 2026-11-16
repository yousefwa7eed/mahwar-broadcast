import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../models/notification_model.dart';

/// صورة إشعار عام (broadcast). الرابط يُفحص أولًا: بعض الرسائل القديمة خزّنت
/// رابط صفحة Google Images في `metadata.image_url`، وفشل التحميل كان يُخفي
/// نفسه (`SizedBox.shrink`) فيظهر الإشعار بلا صورة بلا سبب مفهوم.
///
/// رابط صفحة أو فشل تحميل ⇒ بطاقة صغيرة «تعذر تحميل الصورة» + زر «فتح الرابط»
/// حتى يصل المستخدم للمحتوى رغم ذلك.
class NotificationImage extends StatelessWidget {
  const NotificationImage({super.key, required this.url, this.height = 180});

  final String url;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (!NotificationModel.isDirectImageUrl(url)) {
      return _UnavailableImage(url: url);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        url,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            height: height,
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            alignment: Alignment.center,
            child: const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.orangePrimary,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stack) => _UnavailableImage(url: url),
      ),
    );
  }
}

class _UnavailableImage extends StatelessWidget {
  const _UnavailableImage({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            size: 20,
            color: secondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n?.notificationImageUnavailable ?? 'تعذر تحميل الصورة',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                color: secondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => NotificationModel.launchExternal(url),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.orangePrimary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              l10n?.openLink ?? 'فتح الرابط',
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/link_opener.dart';
import '../../l10n/app_localizations.dart';

/// «المزيد من الخدمات» — صفحة صادقة لمرحلة البيتا: التطبيق تحت الاختبار،
/// والخدمات الجديدة تُفتح واحدة واحدة بعد الاستقرار والاعتماد، وأول مكان
/// يُعلن فيه عن أي خدمة جديدة هو حساب إنستجرام.
class MoreServicesScreen extends StatelessWidget {
  const MoreServicesScreen({super.key});

  static const String instagramUrl =
      'https://www.instagram.com/mahwar_app';
  static const String instagramHandle = '@mahwar_app';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final card = isDark ? AppColors.darkCard : AppColors.lightCard;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: primary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n?.moreServicesTitle ?? 'المزيد من الخدمات',
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: primary,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: AppColors.orangePrimary.withValues(alpha: 0.12),
                  ),
                  child: const Icon(
                    Icons.widgets_rounded,
                    size: 34,
                    color: AppColors.orangePrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                l10n?.moreServicesBetaTitle ?? 'التطبيق تحت الاختبار',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n?.moreServicesBetaBody ??
                    'بنفتح الخدمات واحدة واحدة عشان كل خدمة توصلك بالجودة اللي تستحقها. '
                        'لما نستقر وناخد الاعتماد، هنضيف خدمات أكتر في أقرب فرصة.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 13.5,
                  height: 1.7,
                  color: secondary,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.campaign_outlined,
                          size: 20,
                          color: AppColors.orangePrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n?.moreServicesFollowTitle ??
                                'أول ما تنزل خدمة جديدة تعرفها من هنا',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n?.moreServicesFollowBody ??
                          'كل إعلان عن خدمة جديدة، وأخبار محور، بننشرها على حساب إنستجرام أولًا.',
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12.5,
                        height: 1.6,
                        color: secondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            LinkOpener.openInApp(instagramUrl),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppColors.orangePrimary.withValues(
                              alpha: 0.6,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(
                          Icons.photo_camera_outlined,
                          size: 18,
                          color: AppColors.orangePrimary,
                        ),
                        label: Text(
                          l10n?.moreServicesFollowAction ??
                              'تابعنا $instagramHandle',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.orangePrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

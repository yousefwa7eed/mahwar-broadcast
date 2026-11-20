import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/link_opener.dart';
import '../../l10n/app_localizations.dart';

/// «المزيد من الخدمات» — صفحة صادقة لمرحلة البيتا: التطبيق تحت الاختبار،
/// والخدمات الجديدة تُفتح واحدة واحدة، وأول مكان يُعلن فيه عن أي خدمة جديدة
/// هو حساب إنستجرام، والموقع الرسمي هو الباب الثاني.
///
/// التصميم ثلاثي اللون عمداً (أبيض/أسود/رمادي): لا براند برتقالي هنا،
/// والأيقونة الكبيرة هي أيقونة التطبيق نفسها، وشعار إنستجرام صغير داخل زره.
class MoreServicesScreen extends StatelessWidget {
  const MoreServicesScreen({super.key});

  static const String instagramUrl =
      'https://www.instagram.com/mahwar_app';
  static const String instagramHandle = '@mahwar_app';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark ? Colors.black : Colors.white;
    final foreground = isDark ? Colors.white : Colors.black;
    final gray = isDark ? const Color(0xFF9B9B9B) : const Color(0xFF6B6B6B);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: foreground,
          ),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(32, 0, 32, 28),
          child: Column(
            children: [
              const Spacer(flex: 3),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset(
                  'assets/app_icon.png',
                  width: 84,
                  height: 84,
                ),
              ),
              const SizedBox(height: 26),
              Text(
                l10n?.moreServicesBetaTitle ?? 'التطبيق تحت الاختبار',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Zain',
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  height: 1.3,
                  color: foreground,
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  l10n?.moreServicesBetaBody ??
                      'الخدمات الجديدة بنعلنها على إنستجرام.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 13.5,
                    height: 1.8,
                    color: gray,
                  ),
                ),
              ),
              const Spacer(flex: 4),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () =>
                      LinkOpener.openInApp(MoreServicesScreen.instagramUrl),
                  style: FilledButton.styleFrom(
                    backgroundColor: foreground,
                    foregroundColor: background,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.asset(
                          'assets/Instagram_icon.png',
                          width: 20,
                          height: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        l10n?.moreServicesFollowAction ??
                            'تابعنا $instagramHandle',
                        style: const TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton(
                  onPressed: () =>
                      LinkOpener.openInApp(AppConfig.siteBaseUrl),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: foreground,
                    side: BorderSide(color: foreground.withValues(alpha: 0.28)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    l10n?.moreServicesVisitSite ?? 'زور موقعنا',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


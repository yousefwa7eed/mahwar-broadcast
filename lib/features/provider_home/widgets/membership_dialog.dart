import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/link_opener.dart';
import '../../../core/widgets/confetti_burst.dart';
import '../../../core/widgets/spinning_verified_mark.dart';
import '../../../l10n/app_localizations.dart';

/// بطاقة العضوية: تُفتح باحتفال قصير فوق الشاشة، وتقول للمزوّد بثقة إنه من
/// أوائل مزوّدي محور وإن ظهوره وتفاعله مجاني في مرحلة التأسيس — مع رابط
/// نظام الاشتراك على الموقع لمزيد التفاصيل لاحقًا.
///
/// إن مرّر [workshopName] يبدأ الختم كبيرًا كما هو، ثم بعد نصف ثانية يصغر
/// وينزلق ليستقر بجوار اسم الورشة الذي يظهر معه — لمسة تقدير يراها المزوّد
/// وهو يقرأ اسمه بجوار علامة التوثيق.
Future<void> showMembershipDialog(
  BuildContext context, {
  String workshopName = '',
}) {
  final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  if (!reduceMotion) ConfettiBurst.show(context);

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'membership',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => _MembershipDialog(workshopName: workshopName),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _MembershipDialog extends StatefulWidget {
  const _MembershipDialog({required this.workshopName});

  final String workshopName;

  @override
  State<_MembershipDialog> createState() => _MembershipDialogState();
}

class _MembershipDialogState extends State<_MembershipDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// أول ٠٫٥ ثانية ثبات للختم الكبير، ثم الانتقال التمهيدي (تصغير + ظهور
  /// الاسم) في الـ ٠٫٧ ثانية الباقية. مبنية على Interval بدل Timer حتى لا
  /// تتسرّب مؤقتات عند إغلاق الحوار مبكرًا.
  late final Animation<double> _reveal = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.42, 1, curve: Curves.easeInOutCubic),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isArabic = Directionality.of(context) == TextDirection.rtl;
    final titleFont = isArabic ? 'Zain' : 'Poppins';
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 380),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: AppColors.verifiedBlue.withValues(alpha: 0.18),
              blurRadius: 34,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MembershipIntro(
                workshopName: widget.workshopName,
                reveal: _reveal,
                titleFont: titleFont,
              ),
              const SizedBox(height: 14),
              Text(
                l10n?.membershipDialogTitle ?? 'إنت من أوائل مزوّدي محور',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: titleFont,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: primary,
                ),
              ),
              const SizedBox(height: 10),
              // الزر مثبّت أسفل الحوار: النص الطويل يتمرّر وحده على الشاشات
              // الصغيرة، فلا يخرج زر الإغلاق عن حدود الشاشة أبدًا.
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n?.membershipDialogBody ??
                            'كل حاجة في محور مجانية دلوقتي: ظهورك على الخريطة، اقتراحك للعملاء، والطلبات مفتوحة للجميع.\n\n'
                                'نداء النجدة وسحب الطوارئ مجاني للأبد — في كل المراحل بلا استثناء.\n\n'
                                'بعد فترة التأسيس: العضوية الاختيارية بتفتح ظهورك وورشتك على الخريطة واقتراحك للعملاء وأولوية الطلبات (وللمؤسسات: لكل سيارة خدمة). غير المشترك هيظهر في اختيار طلبات الطوارئ بس، وبترتيب أدنى. السعر والموعد هيتنشروا على موقع محور الأول، ومفيش رسوم على حد من غير موافقته.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 13.5,
                          height: 1.75,
                          color: secondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () =>
                            LinkOpener.openInApp(AppConfig.subscriptionsUrl),
                        icon: const Icon(Icons.public_rounded, size: 16),
                        label: Text(
                          l10n?.membershipSiteLink ?? 'تفاصيل نظام الاشتراك',
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.verifiedBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.verifiedBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    l10n?.okButton ?? 'تمام',
                    style: const TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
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

/// رأس الحوار: الختم الكبير أولًا، ثم — بعد ثبات قصير — يصغر وينزلق بجوار
/// اسم الورشة الذي يتكشّف معه تدريجيًا.
class _MembershipIntro extends StatelessWidget {
  const _MembershipIntro({
    required this.workshopName,
    required this.reveal,
    required this.titleFont,
  });

  final String workshopName;
  final Animation<double> reveal;
  final String titleFont;

  @override
  Widget build(BuildContext context) {
    final name = workshopName.trim();
    if (name.isEmpty) {
      return const SpinningVerifiedMark(size: 56);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: reveal,
      builder: (context, _) {
        final t = reveal.value;
        return SizedBox(
          height: 56,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // عرض الاسم يبدأ صفرًا فيبقى الختم وحده في المنتصف، ثم يتمدد
                // الاسم فيدفع الختم للانزلاق بجواره.
                ClipRect(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: t,
                    child: Opacity(
                      opacity: t,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 240),
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: titleFont,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 7 * t),
                SpinningVerifiedMark(size: 56 - 34 * t),
              ],
            ),
          ),
        );
      },
    );
  }
}

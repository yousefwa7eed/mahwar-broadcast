import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../services/order_alarm_service.dart';

/// مرة واحدة لكل تثبيت — «بعدين» تعني لا إلحاح آخر.
const _introSeenKey = 'incoming_alarm_intro_seen_v1';

/// يشرح للمزوّد — من أول استخدام — إزاي منبّه الطلبات بيعمل، وأن صوته العالي
/// مقصود، وأن سرعة الرد في مصلحته قبل أن «يزعجه» صوت لم يفهم سببه.
///
/// الأسلوب مباشر بلا توسّل: الحقيقة أن الثانية اللي يفوته فيها الطلب قد تكون
/// عميل واقف على الطريق، وأنه هو نفسه من يكسب من سرعة الرد. وخيار إغلاق
/// المنبّه من إعدادات النظام مذكور بصراحة — الإلزام بلا إقناع يدفع المزوّد
/// للكتم الكامل بدل التفاعل.
///
/// زر «فعّل المنبّه» يفتح صفحة صلاحية full-screen intent (أندرويد 14+).
/// آمن في الاختبارات: أي فشل منصة/تخزين يُبتلع.
Future<void> maybeShowIncomingAlarmIntro(BuildContext context) async {
  try {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_introSeenKey) ?? false) return;
    await prefs.setBool(_introSeenKey, true);
    if (!context.mounted) return;

    final enable = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) =>
          _AlarmIntroSheet(l10n: AppLocalizations.of(sheetContext)),
    );
    if (enable == true) {
      unawaited(OrderAlarmService.instance.requestFullScreenIntentPermission());
    }
  } catch (e) {
    debugPrint('[AlarmIntro] skipped: $e');
  }
}

class _AlarmIntroSheet extends StatelessWidget {
  final AppLocalizations? l10n;

  const _AlarmIntroSheet({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        18,
        24,
        MediaQuery.of(context).viewPadding.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.orangePrimary.withValues(alpha: 0.12),
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              size: 34,
              color: AppColors.orangePrimary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n?.alarmIntroTitle ?? 'منبّه الطلبات',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Text(
                l10n?.alarmIntroBody ??
                    'لما يوصلك طلب، يفتح على شاشتك منبّه بصوت عالي واهتزاز، '
                        'ويفضل رانّ لحد ما تفتح تفاصيل الطلب.\n\n'
                        'الصوت عالي عن قصد: الطلب ممكن يكون عميل واقف على '
                        'الطريق، واللي بيرد الأول بياخده.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 14,
                  height: 1.8,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orangePrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                l10n?.alarmIntroEnable ?? 'فعّل المنبّه',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              l10n?.alarmIntroLater ?? 'بعدين',
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 14,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../services/order_alarm_service.dart';

/// مرة واحدة لكل تثبيت — «مش دلوقتي» تعني لا مزيد من الإلحاح.
const _promptedKey = 'exact_alarm_prompted_v1';

/// يشرح بالعربي لماذا نحتاج صلاحية «المنبهات الدقيقة» **قبل** فتح صفحة
/// إعدادات النظام، بدل أن تظهر صفحة إنجليزية مباغتة في وسط قبول العرض.
///
/// إن كان الإذن ممنوحًا أصلًا أو المنصة ليست أندرويد فلا شيء يحدث. آمن في
/// الاختبارات: أي فشل منصة/تخزين يُبتلع بلا أثر.
Future<void> maybePromptExactAlarmPermission(BuildContext context) async {
  try {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    if (await OrderAlarmService.instance.canScheduleExactAlarms()) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_promptedKey) ?? false) return;
    await prefs.setBool(_promptedKey, true);
    if (!context.mounted) return;

    final l10n = AppLocalizations.of(context);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          l10n?.exactAlarmPromptTitle ?? 'خلّي المنبّه يوصل في وقته',
          style: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          l10n?.exactAlarmPromptBody ??
              'عشان يوصلك منبّه المتابعة لو المزوّد اختفى، محور محتاج صلاحية '
                  '«المنبهات الدقيقة» من إعدادات أندرويد. هنفتحهم مرة واحدة — '
                  'فعّلها وارجع للتطبيق.',
          style: const TextStyle(fontFamily: 'Cairo', height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              l10n?.exactAlarmPromptLater ?? 'مش دلوقتي',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              l10n?.exactAlarmPromptEnable ?? 'افتح الإعدادات',
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
          ),
        ],
      ),
    );
    if (proceed == true) {
      await OrderAlarmService.instance.requestExactAlarmsPermission();
    }
  } catch (e) {
    debugPrint('[ExactAlarmPrompt] skipped: $e');
  }
}

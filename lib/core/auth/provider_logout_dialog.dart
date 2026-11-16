import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../widgets/confirm_dialog.dart';
import 'provider_logout_service.dart';

/// حارس ضد النقر المزدوج أثناء فحص الجلسات (الفحص شبكي قبل الخروج).
bool _checking = false;

/// قبل خروج المزوّد: نافذة تأكيد واحدة دائماً (بند 30)، ورسالتها تتغيّر إن
/// كانت هذه آخر جلسة حيّة — تحذير أن النشاط سيتوقف بعد ساعتين. يُسجَّل الخروج
/// على الخادم عند تأكيد آخر جلسة. تُرجع `true` إن جاز متابعة الخروج. أي فشل
/// في الفحص أو التسجيل لا يمنع الخروج المحلي.
Future<bool> confirmProviderLastSessionLogout(
  BuildContext context, {
  ProviderLogoutService? service,
}) async {
  if (_checking) return false;
  _checking = true;

  final providerSession = service ?? ProviderLogoutService();
  bool lastSession;
  try {
    lastSession = await providerSession.isLastSession();
  } catch (_) {
    // فشل الشبكة أثناء الفحص: تأكيد عادي بلا ادّعاء أن الجلسة الأخيرة.
    lastSession = false;
  } finally {
    _checking = false;
  }

  if (!context.mounted) return false;

  final l10n = AppLocalizations.of(context);
  final confirmed = await showConfirmDialog(
    context,
    title: l10n?.logoutConfirmTitle ?? 'تسجيل الخروج؟',
    message: lastSession
        ? (l10n?.providerLogoutLastSessionBody ??
              'نشاطك هيتوقف بعد ساعتين، سجّل دخول تاني عشان يرجع نشاطك')
        : (l10n?.logoutConfirmBody ??
              'هتحتاج تسجّل دخول تاني بنفس رقمك لما ترجع.'),
    confirmLabel: l10n?.logoutConfirmAction ?? 'تسجيل الخروج',
    cancelLabel: l10n?.cancelAction ?? 'تراجع',
  );
  if (!confirmed) return false;

  if (lastSession) {
    try {
      await providerSession.markLoggedOut();
    } catch (_) {
      // أسوأ حالة: يظل المزوّد ظاهرًا ساعتين إضافيتين — لا نمنع خروجه.
    }
  }
  return true;
}

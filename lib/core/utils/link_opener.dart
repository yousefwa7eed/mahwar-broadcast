import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../constants/app_colors.dart';
import '../services/app_messenger.dart';

/// يفتح روابط الويب داخل متصفح مضمّن (Custom Tabs على أندرويد /
/// SFSafariViewController على iOS) بدل الخروج إلى المتصفح الخارجي، ليبقى
/// المستخدم في سياق التطبيق. لا يفتح إلا روابط http/https — أي مخطط آخر
/// (tel:, geo:, خريطة نظام) يبقى على مسار الخروج الخارجي المُصرّح به.
class LinkOpener {
  const LinkOpener._();

  static _BrowserLaunchIndicator? _activeIndicator;

  static Future<bool> openInApp(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }

    // تبويب المتصفح المضمّن يحتاج ثوانيَ على الجهاز البطيء قبل أن يظهر أي
    // أثر للضغط؛ المؤشر يعطي المستخدم إشارة فورية أنه في طور الفتح.
    _activeIndicator?.dismiss();
    final indicator = _BrowserLaunchIndicator.show();
    _activeIndicator = indicator;

    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      // فشل الفتح لا يجب أن يكسر تدفق الإشعار أو الشاشة.
      launched = false;
    }

    if (launched) {
      indicator.untilBrowserVisible();
    } else {
      indicator.dismiss();
    }
    return launched;
  }
}

/// كارت انتظار فوق الشاشة الحالية أثناء انتقال المتصفح المضمّن. يُزال لحظة
/// اختفاء التطبيق عن الواجهة (أندرويد)، أو بعد مهلة قصيرة كحد أقصى فلا
/// يعلق أبدًا (iOS يعرض المتصفح دون تغيير حالة التطبيق).
class _BrowserLaunchIndicator with WidgetsBindingObserver {
  _BrowserLaunchIndicator._(this._entry) {
    WidgetsBinding.instance.addObserver(this);
  }

  static const Duration _minVisible = Duration(milliseconds: 600);
  static const Duration _hardCap = Duration(milliseconds: 2500);

  final OverlayEntry? _entry;
  final DateTime _shownAt = DateTime.now();
  Timer? _minTimer;
  Timer? _capTimer;
  bool _launcherReturned = false;
  bool _leftForeground = false;
  bool _dismissed = false;

  static _BrowserLaunchIndicator show() {
    final overlay = AppMessenger.navigatorKey.currentState?.overlay;
    if (overlay == null) return _BrowserLaunchIndicator._(null);
    final entry = OverlayEntry(builder: (_) => const _OpeningBrowserCard());
    overlay.insert(entry);
    return _BrowserLaunchIndicator._(entry);
  }

  void untilBrowserVisible() {
    if (_dismissed) return;
    _launcherReturned = true;
    if (_leftForeground) {
      dismiss();
      return;
    }
    final elapsed = DateTime.now().difference(_shownAt);
    final remaining = _minVisible - elapsed;
    _minTimer = Timer(remaining.isNegative ? Duration.zero : remaining, () {
      if (_leftForeground) dismiss();
    });
    _capTimer = Timer(_hardCap, dismiss);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_dismissed) return;
    if (state == AppLifecycleState.resumed) {
      dismiss();
      return;
    }
    _leftForeground = true;
    if (_launcherReturned) dismiss();
  }

  void dismiss() {
    if (_dismissed) return;
    _dismissed = true;
    _minTimer?.cancel();
    _capTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (identical(LinkOpener._activeIndicator, this)) {
      LinkOpener._activeIndicator = null;
    }
    final entry = _entry;
    if (entry != null && entry.mounted) entry.remove();
  }
}

class _OpeningBrowserCard extends StatelessWidget {
  const _OpeningBrowserCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text =
        AppLocalizations.of(context)?.openingBrowser ?? 'جارٍ فتح المتصفح...';

    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          // يحجب اللمس المزدوج أثناء الانتقال لكن بلا تعتيم مزعج.
          const ModalBarrier(
            dismissible: false,
            color: Color(0x14000000),
          ),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 180),
              builder: (_, value, child) =>
                  Opacity(opacity: value, child: child),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.30 : 0.10,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.orangePrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

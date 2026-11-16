import 'package:url_launcher/url_launcher.dart';

/// يفتح روابط الويب داخل متصفح مضمّن (Custom Tabs على أندرويد /
/// SFSafariViewController على iOS) بدل الخروج إلى المتصفح الخارجي، ليبقى
/// المستخدم في سياق التطبيق. لا يفتح إلا روابط http/https — أي مخطط آخر
/// (tel:, geo:, خريطة نظام) يبقى على مسار الخروج الخارجي المُصرّح به.
class LinkOpener {
  const LinkOpener._();

  static Future<bool> openInApp(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return false;
    }
    try {
      return await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      // فشل الفتح لا يجب أن يكسر تدفق الإشعار أو الشاشة.
      return false;
    }
  }
}

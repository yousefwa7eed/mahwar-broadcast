import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// رقم إصدار التطبيق من مصدر واحد: حقل `version` في `pubspec.yaml`.
///
/// لا يُكتب الرقم في أي شاشة يدويًا؛ كل عرض يقرأ من هنا، وتغيير الإصدار
/// مستقبلًا يقتصر على سطر واحد في `pubspec.yaml`.
class AppVersion {
  AppVersion._();

  static final AppVersion instance = AppVersion._();

  /// نص جاهز للعرض مثل `v1.0.0 (1)`، يُحدَّث بعد التحميل في `main()`.
  final ValueNotifier<String> label = ValueNotifier<String>('');

  String version = '';
  String buildNumber = '';

  String get text {
    if (version.isEmpty) return '';
    return buildNumber.isEmpty ? 'v$version' : 'v$version ($buildNumber)';
  }

  /// أي فشل منصة يُبتلع: عرض الإصدار ليس سببًا لمنع الإقلاع.
  Future<void> load() async {
    if (version.isNotEmpty) return;
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.version;
      buildNumber = info.buildNumber;
      label.value = text;
    } catch (error) {
      debugPrint('[AppVersion] load failed: $error');
    }
  }

  @visibleForTesting
  void resetForTesting() {
    version = '';
    buildNumber = '';
    label.value = '';
  }
}

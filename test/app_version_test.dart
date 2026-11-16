import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/services/app_version.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() => AppVersion.instance.resetForTesting());

  test('blank before load', () {
    expect(AppVersion.instance.text, '');
    expect(AppVersion.instance.label.value, '');
  });

  test('formats version with build number', () async {
    PackageInfo.setMockInitialValues(
      appName: 'mahwar',
      packageName: 'com.example.mahwar',
      version: '1.2.3',
      buildNumber: '7',
      buildSignature: '',
    );

    await AppVersion.instance.load();

    expect(AppVersion.instance.text, 'v1.2.3 (7)');
    expect(AppVersion.instance.label.value, 'v1.2.3 (7)');
  });

  test('omits build number when empty', () async {
    PackageInfo.setMockInitialValues(
      appName: 'mahwar',
      packageName: 'com.example.mahwar',
      version: '1.2.3',
      buildNumber: '',
      buildSignature: '',
    );

    await AppVersion.instance.load();

    expect(AppVersion.instance.text, 'v1.2.3');
  });

  test('load is idempotent', () async {
    PackageInfo.setMockInitialValues(
      appName: 'mahwar',
      packageName: 'com.example.mahwar',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );

    await AppVersion.instance.load();
    await AppVersion.instance.load();

    expect(AppVersion.instance.version, '1.0.0');
    expect(AppVersion.instance.buildNumber, '1');
  });
}

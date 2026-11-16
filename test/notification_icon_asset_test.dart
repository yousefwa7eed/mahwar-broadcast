import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('notification status icon exists for every density', () {
    for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
      final file = File(
        'android/app/src/main/res/drawable-$density/ic_stat_mahwar.png',
      );
      expect(file.existsSync(), isTrue, reason: file.path);
      expect(file.lengthSync(), greaterThan(0), reason: file.path);
    }
  });

  test('manifest points FCM at the monochrome status icon', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    expect(
      manifest,
      contains('com.google.firebase.messaging.default_notification_icon'),
    );
    expect(manifest, contains('@drawable/ic_stat_mahwar'));
    expect(
      manifest,
      contains('com.google.firebase.messaging.default_notification_color'),
    );
  });

  test('pubspec declares the 3d car asset folder', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/3d car/'));
  });

  test('3D car header images exist for both locales', () {
    for (final name in ['3d car ceow.png', '3d car ceow2.png']) {
      final file = File('assets/3d car/$name');
      expect(file.existsSync(), isTrue, reason: file.path);
      expect(file.lengthSync(), greaterThan(0), reason: file.path);
    }
  });
}

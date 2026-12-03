import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mahwar/core/theme/app_theme.dart';

/// يحمّل خطوط التطبيق الحقيقية داخل الاختبارات (flutter test لا يحمّل خطوط
/// التطبيق تلقائيًا)، لأن مقاييس الخط هي جوهر هذه المجموعة.
Future<void> _loadFonts() async {
  Future<ByteData> asset(String path) =>
      Future.value(ByteData.sublistView(File(path).readAsBytesSync()));
  final jobs = <Future<void>>[
    (FontLoader('Cairo')..addFont(asset('assets/fonts/Cairo/Cairo-Regular.ttf'))).load(),
    (FontLoader('Cairo')..addFont(asset('assets/fonts/Cairo/Cairo-Bold.ttf'))).load(),
    (FontLoader('Zain')..addFont(asset('assets/fonts/Zain/Zain-Bold.ttf'))).load(),
    (FontLoader('Poppins')..addFont(asset('assets/fonts/Poppins/Poppins-Bold.ttf'))).load(),
  ];
  await Future.wait(jobs);
}

double _lineHeight(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
  )..layout();
  return painter.height;
}

/// خطوط تُستخدم في عناوين أزرار التطبيق: Cairo عربي أساسي، Zain عناوين
/// العرض، Poppins واجهة إنجليزية.
const _fontCases = [
  ('Cairo', 'حسناً'),
  ('Zain', 'تتبع الطلب'),
  ('Poppins', 'Track Order'),
];

void main() {
  setUpAll(_loadFonts);

  for (final themeName in ['light', 'dark']) {
    final theme = themeName == 'light'
        ? AppTheme.lightTheme
        : AppTheme.darkTheme;

    test('$themeName: theme button paddings have zero vertical component', () {
      // أي حشوة رأسية في ثيم الأزرار + ارتفاع ثابت للزر = نص مقصوص من فوق
      // وتحت (خط Cairo سطره ≈١٫٩× الحجم). الارتفاع يتحدد من الزر نفسه.
      final styles = <String, ButtonStyle?>{
        'elevated': theme.elevatedButtonTheme.style,
        'outlined': theme.outlinedButtonTheme.style,
        'text': theme.textButtonTheme.style,
      };
      for (final e in styles.entries) {
        final style = e.value;
        if (style == null) continue;
        final padding = style.padding!.resolve(const <WidgetState>{})! as EdgeInsets;
        expect(
          padding.vertical,
          0.0,
          reason: '${e.key} button theme has vertical padding $padding',
        );
      }
    });

    test('$themeName: fixed-height buttons fit label line heights', () {
      final elevatedPadding = theme.elevatedButtonTheme.style!.padding!.resolve(
        const <WidgetState>{},
      )! as EdgeInsets;
      // أشيع ارتفاعات ثابتة مستخدمة في الشاشات لأزرار الـ CTA.
      const buttonHeights = [42.0, 44.0, 46.0, 48.0, 50.0, 52.0, 54.0];
      const labelSizes = [14.0, 15.0, 16.0, 18.0];
      const scales = [1.0, 1.15];

      for (final height in buttonHeights) {
        final inner = height - elevatedPadding.vertical;
        for (final (family, text) in _fontCases) {
          for (final size in labelSizes) {
            for (final scale in scales) {
              final line = _lineHeight(
                text,
                TextStyle(
                  fontFamily: family,
                  fontSize: size * scale,
                  fontWeight: FontWeight.bold,
                ),
              );
              expect(
                line,
                lessThanOrEqualTo(inner),
                reason: 'family=$family height=$height fontSize=$size '
                    'scale=$scale line=$line inner=$inner',
              );
            }
          }
        }
      }
    });
  }
}

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';

/// انتقال الصفحات الموحّد: تلاشي ناعم مع انزلاق خفيف لأعلى بدل التكبير/القفزة
/// الافتراضية على أندرويد. iOS/ماك يبقيان على انتقال كوبيرتينو الأفقي لأنه
/// الأصلي هناك ويحافظ على سحب الرجوع من الحافة.
const PageTransitionsTheme _appPageTransitions = PageTransitionsTheme(
  builders: <TargetPlatform, PageTransitionsBuilder>{
    TargetPlatform.android: SmoothPageTransitionsBuilder(),
    TargetPlatform.fuchsia: SmoothPageTransitionsBuilder(),
    TargetPlatform.linux: SmoothPageTransitionsBuilder(),
    TargetPlatform.windows: SmoothPageTransitionsBuilder(),
    TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
  },
);

/// مدّة فتح الصفحة ورجوعها؛ أبطأ قليلًا عند الفتح حتى تُقرأ الحركة.
const Duration kPageTransitionDuration = Duration(milliseconds: 420);
const Duration kPageReverseTransitionDuration = Duration(milliseconds: 320);

/// الحركة المشتركة: شفافية متزامنة مع انزلاق ٤٪ من الشاشة لأعلى — حركة
/// محسوسة بلا تشتيت. تُستخدم في انتقال المسارات وفي تبديل تبويبات الرئيسية
/// حتى يبقى الإحساس واحدًا في كل مكان.
Widget buildSmoothPageTransition({
  required Animation<double> animation,
  required Widget child,
}) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
  );
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}

class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Duration get transitionDuration => kPageTransitionDuration;

  @override
  Duration get reverseTransitionDuration => kPageReverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildSmoothPageTransition(animation: animation, child: child);
  }
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AppTypography.fontCairo,
      primaryColor: AppColors.orangePrimary,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.orangePrimary,
        secondary: AppColors.orangeLight,
        surface: AppColors.lightSurface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.lightTextPrimary,
      ),
      pageTransitionsTheme: _appPageTransitions,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightCard,
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.05),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.orangePrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          // بلا حشوة رأسية: خط Cairo عالي السطر (~١٫٩× الحجم)، وأي حشوة
          // رأسية مع ارتفاع ثابت للزر (SizedBox(height: 46) مثلًا) تقصّ
          // النص من فوق وتحت. الارتفاع بيتحدد من minSize (٤٠) أو الارتفاع
          // الثابت للزر نفسه.
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontCairo,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      // نفس قاعدة ElevatedButton: بلا حشوة رأسية إطلاقًا. Flutter M3 الافتراضي
      // كذلك (رأسية ٠)، لكن نثبّتها هنا حتى لا تعتمد سلامة النصوص على
      // افتراضيات الـ SDK — أي زر بارتفاع ثابت يقصّ النص لو دخلت حشوة رأسية.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: AppTypography.fontCairo,
      primaryColor: AppColors.orangePrimary,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.orangePrimary,
        secondary: AppColors.orangeLight,
        surface: AppColors.darkSurface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.darkTextPrimary,
      ),
      pageTransitionsTheme: _appPageTransitions,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.orangePrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          // بلا حشوة رأسية: خط Cairo عالي السطر (~١٫٩× الحجم)، وأي حشوة
          // رأسية مع ارتفاع ثابت للزر (SizedBox(height: 46) مثلًا) تقصّ
          // النص من فوق وتحت. الارتفاع بيتحدد من minSize (٤٠) أو الارتفاع
          // الثابت للزر نفسه.
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle: const TextStyle(
            fontFamily: AppTypography.fontCairo,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      // نفس قاعدة ElevatedButton: بلا حشوة رأسية إطلاقًا. Flutter M3 الافتراضي
      // كذلك (رأسية ٠)، لكن نثبّتها هنا حتى لا تعتمد سلامة النصوص على
      // افتراضيات الـ SDK — أي زر بارتفاع ثابت يقصّ النص لو دخلت حشوة رأسية.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
    );
  }
}

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Tema terang aplikasi — sesuai Design.md §2.2, §2.3, §2.6.
class AppTheme {
  static const double radiusSm = 999; // input, button
  static const double radiusMd = 24; // card
  static const double radiusLg = 28; // bottom sheet, modal

  static ThemeData get lightTheme {
    final textTheme = _textTheme();

    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: const _ReducedMotionPageTransitionsTheme(),
      fontFamily: 'Plus Jakarta Sans',
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        secondary: AppColors.accentYellow,
        onSecondary: AppColors.text,
        surface: AppColors.surface,
        onSurface: AppColors.text,
        error: AppColors.danger,
        onError: AppColors.onPrimary,
        outline: AppColors.border,
      ),
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.disabled,
          disabledForegroundColor: AppColors.onPrimary,
          minimumSize: const Size(48, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.textSecondary,
        ),
        border: _inputBorder(AppColors.border, 1),
        enabledBorder: _inputBorder(AppColors.border, 1),
        focusedBorder: _inputBorder(AppColors.primary, 1.5),
        errorBorder: _inputBorder(AppColors.danger, 1.5),
        focusedErrorBorder: _inputBorder(AppColors.danger, 1.5),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.surface,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => AppColors.onPrimary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.disabled,
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSm),
        ),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  /// TextTheme — Plus Jakarta Sans (Design.md §2.2).
  static TextTheme _textTheme() {
    TextStyle s(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontSize: size,
      fontWeight: weight,
      color: color,
    );

    return TextTheme(
      headlineLarge: s(32, FontWeight.bold, AppColors.text), // H1
      displayLarge: s(40, FontWeight.bold, AppColors.text),
      headlineSmall: s(28, FontWeight.bold, AppColors.text),
      headlineMedium: s(20, FontWeight.w600, AppColors.text), // H2
      titleLarge: s(20, FontWeight.w600, AppColors.text), // H2 (section)
      titleMedium: s(16, FontWeight.w600, AppColors.text), // H3
      titleSmall: s(14, FontWeight.w600, AppColors.text),
      bodyLarge: s(16, FontWeight.w400, AppColors.text),
      bodyMedium: s(14, FontWeight.w400, AppColors.text),
      bodySmall: s(12, FontWeight.w500, AppColors.textSecondary), // caption
      labelLarge: s(14, FontWeight.w600, AppColors.text), // button
      labelMedium: s(12, FontWeight.w500, AppColors.textSecondary),
      labelSmall: s(12, FontWeight.w500, AppColors.textSecondary),
    );
  }
}

class _ReducedMotionPageTransitionsTheme extends PageTransitionsTheme {
  const _ReducedMotionPageTransitionsTheme()
    : super(
        builders: const {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.fuchsia: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
        },
      );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return super.buildTransitions(
      route,
      context,
      disableAnimations ? kAlwaysCompleteAnimation : animation,
      disableAnimations ? kAlwaysDismissedAnimation : secondaryAnimation,
      child,
    );
  }

  @override
  DelegatedTransitionBuilder? delegatedTransition(TargetPlatform platform) {
    final transition = super.delegatedTransition(platform);
    if (transition == null) return null;
    return (context, animation, secondaryAnimation, allowSnapshotting, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      return transition(
        context,
        animation,
        secondaryAnimation,
        allowSnapshotting,
        child,
      );
    };
  }
}

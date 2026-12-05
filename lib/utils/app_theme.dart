import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';

class AppTheme {
  static const double buttonRadius = 12;
  static const double pillRadius = 999;
  static const double inputRadius = 16;
  static const double radiusMd = 24; // card
  static const double radiusLg = 28; // bottom sheet, modal

  static final lightTheme = _build(AppPalette.light, Brightness.light);
  static final darkTheme = _build(AppPalette.dark, Brightness.dark);

  static BoxDecoration surfaceDecoration(
    BuildContext context, {
    required BorderRadius borderRadius,
    bool paintBorder = true,
  }) {
    final colors = AppColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: colors.surface,
      gradient: dark
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [const Color(0xFF191919), colors.surface],
            )
          : null,
      borderRadius: borderRadius,
      border: paintBorder ? Border.all(color: colors.border) : null,
      boxShadow: dark
          ? const [
              BoxShadow(
                color: Color(0x52000000),
                offset: Offset(0, 4),
                blurRadius: 12,
              ),
            ]
          : const [
              BoxShadow(
                color: Color(0x0F000000),
                offset: Offset(0, 2),
                blurRadius: 8,
              ),
              BoxShadow(
                color: Color(0x0A000000),
                offset: Offset(0, 1),
                blurRadius: 2,
              ),
            ],
    );
  }

  static ThemeData _build(AppPalette colors, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final textTheme = _textTheme(colors);
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(buttonRadius),
    );
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primarySoft,
      onPrimaryContainer: colors.primary,
      secondary: colors.accentYellow,
      onSecondary: AppColors.onAccent,
      secondaryContainer: colors.primarySoft,
      onSecondaryContainer: colors.text,
      tertiary: colors.success,
      onTertiary: dark ? AppColors.text : AppColors.onPrimary,
      error: colors.danger,
      onError: dark ? AppColors.text : AppColors.onPrimary,
      errorContainer: colors.dangerSoft,
      onErrorContainer: colors.danger,
      surface: colors.surface,
      onSurface: colors.text,
      onSurfaceVariant: colors.textSecondary,
      surfaceContainerLowest: colors.bg,
      surfaceContainerLow: colors.surface,
      surfaceContainer: colors.surface,
      surfaceContainerHigh: colors.surface,
      surfaceContainerHighest: colors.photoPlaceholder,
      outline: colors.textSecondary,
      outlineVariant: colors.border,
      inverseSurface: colors.text,
      onInverseSurface: colors.bg,
      inversePrimary: dark ? AppColors.primary : AppColors.accentYellow,
    );

    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: const _ReducedMotionPageTransitionsTheme(),
      fontFamily: 'Plus Jakarta Sans',
      colorScheme: scheme,
      extensions: [colors],
      scaffoldBackgroundColor: colors.bg,
      canvasColor: colors.bg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle: dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: colors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          disabledBackgroundColor: colors.disabled,
          disabledForegroundColor: colors.neutral,
          minimumSize: const Size(48, 56),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          disabledBackgroundColor: colors.disabled,
          disabledForegroundColor: colors.neutral,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: colors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: buttonShape,
              textStyle: textTheme.labelLarge,
            ).copyWith(
              side: WidgetStateProperty.resolveWith(
                (states) => BorderSide(
                  color: states.contains(WidgetState.disabled)
                      ? colors.disabled
                      : colors.primary,
                  width: 1.5,
                ),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        border: _inputBorder(colors.border, 1),
        enabledBorder: _inputBorder(colors.border, 1),
        focusedBorder: _inputBorder(colors.primary, 1.5),
        errorBorder: _inputBorder(colors.danger, 1.5),
        focusedErrorBorder: _inputBorder(colors.danger, 1.5),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.surface,
        selectedItemColor: colors.primary,
        unselectedItemColor: colors.navInactive,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.textSecondary;
          }
          return states.contains(WidgetState.selected)
              ? colors.onPrimary
              : colors.surface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return colors.disabled;
          return states.contains(WidgetState.selected)
              ? colors.primary
              : colors.textSecondary;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
      ),
      dialogTheme: DialogThemeData(backgroundColor: colors.surface),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(pillRadius),
        ),
      ),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(inputRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  /// TextTheme — Plus Jakarta Sans (Design.md §2.2).
  static TextTheme _textTheme(AppPalette colors) {
    TextStyle s(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontSize: size,
      fontWeight: weight,
      color: color,
    );

    return TextTheme(
      headlineLarge: s(32, FontWeight.bold, colors.text), // H1
      displayLarge: s(40, FontWeight.bold, colors.text),
      headlineSmall: s(28, FontWeight.bold, colors.text),
      headlineMedium: s(20, FontWeight.w600, colors.text), // H2
      titleLarge: s(20, FontWeight.w600, colors.text), // H2 (section)
      titleMedium: s(16, FontWeight.w600, colors.text), // H3
      titleSmall: s(14, FontWeight.w600, colors.text),
      bodyLarge: s(16, FontWeight.w400, colors.text),
      bodyMedium: s(14, FontWeight.w400, colors.text),
      bodySmall: s(12, FontWeight.w500, colors.textSecondary), // caption
      labelLarge: s(14, FontWeight.w600, colors.text), // button
      labelMedium: s(12, FontWeight.w500, colors.textSecondary),
      labelSmall: s(12, FontWeight.w500, colors.textSecondary),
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

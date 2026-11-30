import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class AppTheme {
  /// Be Vietnam Pro (OFL, assets/fonts/BeVietnamPro-OFL.txt): engineered for Vietnamese diacritics on HD+ screens.
  static const fontFamily = 'BeVietnamPro';

  /// Builds the light or dark theme, whichever [AppColors.dark] says.
  static ThemeData build(UiDensity density) {
    final scale = DensityScale.of(density);
    final dark = AppColors.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.onAccent,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.ink,
      secondary: AppColors.primary,
      onSecondary: AppColors.onAccent,
      secondaryContainer: AppColors.primarySoft,
      onSecondaryContainer: AppColors.ink,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.muted,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceTint,
      outline: AppColors.line,
      outlineVariant: AppColors.hairline,
      error: AppColors.danger,
      onError: AppColors.onAccent,
    );

    TextStyle text(double size, FontWeight weight, {Color? color, double height = 1.38, double? letterSpacing}) => TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.ink,
      height: height,
      letterSpacing: letterSpacing,
    );

    final buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md));
    final buttonSize = Size.fromHeight(scale.minTouchTarget);
    final buttonText = text(scale.body, FontWeight.w600, height: 1.2);

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      fontFamily: fontFamily,
      dividerColor: AppColors.hairline,
      textTheme: TextTheme(
        displaySmall: text(scale.headline * 1.35, FontWeight.w600, height: 1.05, letterSpacing: -1.2),
        headlineMedium: text(scale.headline, FontWeight.w700, height: 1.2, letterSpacing: -0.4),
        headlineSmall: text(scale.headline * 0.88, FontWeight.w700, height: 1.22, letterSpacing: -0.3),
        titleLarge: text(scale.title, FontWeight.w700, height: 1.25, letterSpacing: -0.2),
        titleMedium: text(scale.body + 1.5, FontWeight.w600, height: 1.3),
        titleSmall: text(scale.body, FontWeight.w600, height: 1.3),
        bodyLarge: text(scale.body, FontWeight.w400),
        bodyMedium: text(scale.body - 1, FontWeight.w400, color: AppColors.inkSub),
        bodySmall: text(scale.body - 2.5, FontWeight.w400, color: AppColors.muted),
        labelLarge: text(scale.body, FontWeight.w600, height: 1.2),
        labelMedium: text(scale.body - 2.5, FontWeight.w600, height: 1.2),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: text(scale.title * 0.95, FontWeight.w700, letterSpacing: -0.2),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.hairline),
        ),
      ),
      listTileTheme: ListTileThemeData(iconColor: AppColors.muted, textColor: AppColors.ink),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          elevation: 0,
          shape: buttonShape,
          textStyle: buttonText,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onAccent,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: buttonText,
          foregroundColor: AppColors.ink,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: AppColors.line, width: 1.25),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary, textStyle: buttonText),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onAccent,
        elevation: 4,
        extendedTextStyle: buttonText,
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primarySoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text(
            12,
            s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        contentTextStyle: text(14, FontWeight.w500, color: AppColors.background),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.primary, width: 1.75),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primarySoft,
        side: BorderSide(color: AppColors.line),
        shape: const StadiumBorder(),
        labelStyle: text(13.5, FontWeight.w500),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.primary),
    );
  }
}

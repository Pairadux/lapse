import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';
import 'spacing.dart';

abstract class AppTheme {
  /// For the app's own headlines and big numbers, merged into a style that
  /// gives the size and color. Never for cards, deck names, buttons, lists or
  /// settings. The font ships with the app and has no Japanese, so that still
  /// comes from the fallback every style here has.
  static const headline = TextStyle(
    fontFamily: 'Archivo',
    fontWeight: FontWeight.w800,
  );

  static const _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: ZoomPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
      TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
    },
  );

  /// Draws kanji in their Japanese shapes.
  ///
  /// Chinese and Japanese share character codes for kanji they write
  /// differently, such as 直 and 骨. Left alone, each device picks the shapes,
  /// going by its own language. The locale settles it where the system chooses
  /// fonts by language, and the font name on Apple's.
  static TextTheme _withJapaneseShapes(TextTheme theme) {
    TextStyle japanese(TextStyle? style) =>
        (style ?? const TextStyle()).copyWith(
          locale: const Locale('ja'),
          fontFamilyFallback: const ['Hiragino Sans'],
        );
    return TextTheme(
      displayLarge: japanese(theme.displayLarge),
      displayMedium: japanese(theme.displayMedium),
      displaySmall: japanese(theme.displaySmall),
      headlineLarge: japanese(theme.headlineLarge),
      headlineMedium: japanese(theme.headlineMedium),
      headlineSmall: japanese(theme.headlineSmall),
      titleLarge: japanese(theme.titleLarge),
      titleMedium: japanese(theme.titleMedium),
      titleSmall: japanese(theme.titleSmall),
      bodyLarge: japanese(theme.bodyLarge),
      bodyMedium: japanese(theme.bodyMedium),
      bodySmall: japanese(theme.bodySmall),
      labelLarge: japanese(theme.labelLarge),
      labelMedium: japanese(theme.labelMedium),
      labelSmall: japanese(theme.labelSmall),
    );
  }

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    pageTransitionsTheme: _pageTransitions,
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(days: 365)),
    colorScheme: ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: AppColors.textOnPrimary,
      primaryContainer: AppColors.primaryDark,
      secondary: AppColors.secondary,
      onSecondary: AppColors.textOnPrimary,
      secondaryContainer: AppColors.secondaryDark,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.surfaceBright,
      error: AppColors.error,
      onError: AppColors.textOnPrimary,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
    ),
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      titleSpacing: Spacing.sm,
      actionsPadding: EdgeInsets.only(right: Spacing.sm),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        side: const BorderSide(color: AppColors.outline, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xl,
          vertical: Spacing.md,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.outline),
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.xl,
          vertical: Spacing.md,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.lg,
          vertical: Spacing.sm,
        ),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.textOnPrimary,
      elevation: 2,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceElevated,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        borderSide: const BorderSide(color: AppColors.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        borderSide: const BorderSide(color: AppColors.error, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Spacing.lg,
        vertical: Spacing.md,
      ),
      hintStyle: const TextStyle(color: AppColors.textTertiary),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.outline,
      thickness: 1,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.surface,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.textTertiary,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceBright,
      contentTextStyle: const TextStyle(color: AppColors.textPrimary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    // material_ui dims behind Material 3 dialogs and drawers with the
    // scheme's scrim at 32%; keep the 54% black the app was designed with.
    dialogTheme: DialogThemeData(
      // Material's dialog widths. Without a maximum, long text or a list
      // stretches a dialog across a wide window.
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
      barrierColor: Colors.black54,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusXl),
      ),
    ),
    drawerTheme: const DrawerThemeData(scrimColor: Colors.black54),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        side: const BorderSide(color: AppColors.outline, width: 1),
      ),
    ),
    textTheme: _withJapaneseShapes(
      const TextTheme(
        headlineLarge: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
        ),
        headlineMedium: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.bold,
        ),
        headlineSmall: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        titleLarge: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        titleSmall: TextStyle(
          color: AppColors.textSecondary,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(color: AppColors.textPrimary),
        bodyMedium: TextStyle(color: AppColors.textPrimary),
        bodySmall: TextStyle(color: AppColors.textSecondary),
        labelLarge: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
        labelMedium: TextStyle(color: AppColors.textSecondary),
        labelSmall: TextStyle(color: AppColors.textTertiary),
      ),
    ),
  );

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    pageTransitionsTheme: _pageTransitions,
    colorScheme: ColorScheme.light(
      primary: AppColors.primaryDark,
      onPrimary: AppColors.textOnPrimary,
      secondary: AppColors.secondaryDark,
      onSecondary: AppColors.textOnPrimary,
      surface: AppColors.surfaceLight,
      onSurface: AppColors.textPrimaryLight,
      error: AppColors.error,
      outline: AppColors.outline,
    ),
    scaffoldBackgroundColor: AppColors.backgroundLight,
  );
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_dimensions.dart';
import 'app_text_styles.dart';

/// Centralized Material 3 Theme Architecture for VYOM.
/// Provides one authoritative Light theme and one authoritative Dark theme
/// backed by [VyomColorTokens].
abstract class AppTheme {
  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    },
  );

  static ThemeData get lightTheme => _buildTheme(VyomColorTokens.light);

  static ThemeData get darkTheme => _buildTheme(VyomColorTokens.dark);

  static ThemeData _buildTheme(VyomColorTokens tokens) {
    final bool isDark = tokens.isDark;
    final Color interactiveAccent = tokens.interactiveAccent;

    final ColorScheme colorScheme = ColorScheme(
      brightness: tokens.brightness,
      primary: tokens.primary,
      onPrimary: tokens.textOnPrimary,
      primaryContainer: tokens.primarySoft,
      onPrimaryContainer: isDark ? tokens.textPrimary : tokens.primary,
      secondary: tokens.secondaryAccent,
      onSecondary: tokens.textOnPrimary,
      secondaryContainer: tokens.surfaceSecondary,
      onSecondaryContainer: tokens.textPrimary,
      tertiary: tokens.textSecondary,
      onTertiary: tokens.textOnPrimary,
      tertiaryContainer: tokens.surfaceElevated,
      onTertiaryContainer: tokens.textPrimary,
      error: tokens.error,
      onError: tokens.textOnPrimary,
      errorContainer: isDark
          ? const Color(0xFF3E1D23)
          : const Color(0xFFF9E5E7),
      onErrorContainer: isDark
          ? const Color(0xFFF5C2C7)
          : const Color(0xFF7A1F2B),
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      onSurfaceVariant: tokens.textSecondary,
      outline: tokens.border,
      outlineVariant: tokens.divider,
      surfaceContainerLowest: tokens.surface,
      surfaceContainerLow: tokens.background,
      surfaceContainer: tokens.surfaceSecondary,
      surfaceContainerHigh: tokens.surfaceElevated,
      surfaceContainerHighest: tokens.borderSubtle,
    );

    final TextTheme textTheme = AppTextStyles.textTheme(
      primary: tokens.textPrimary,
      secondary: tokens.textSecondary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: tokens.brightness,
      extensions: <ThemeExtension<dynamic>>[tokens],
      pageTransitionsTheme: _pageTransitions,
      primaryColor: tokens.primary,
      fontFamily: AppTextStyles.fontFamily,
      fontFamilyFallback: AppTextStyles.fontFamilyFallback,
      scaffoldBackgroundColor: tokens.background,
      canvasColor: tokens.background,
      cardColor: tokens.surface,
      dividerColor: tokens.divider,
      iconTheme: IconThemeData(color: tokens.textPrimary),
      primaryIconTheme: IconThemeData(color: tokens.primary),
      colorScheme: colorScheme,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.surface.withValues(alpha: 0.94),
        foregroundColor: tokens.textPrimary,
        iconTheme: IconThemeData(color: tokens.textPrimary),
        actionsIconTheme: IconThemeData(color: tokens.textPrimary),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: AppTextStyles.titleSm(color: tokens.textPrimary),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: tokens.surface,
          systemNavigationBarIconBrightness: isDark
              ? Brightness.light
              : Brightness.dark,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: tokens.surface,
        selectedItemColor: interactiveAccent,
        unselectedItemColor: tokens.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: AppTextStyles.labelSm(color: interactiveAccent),
        unselectedLabelStyle: AppTextStyles.labelSm(
          color: tokens.textSecondary,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: tokens.surface,
        indicatorColor: tokens.primarySoft,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: interactiveAccent);
          }
          return IconThemeData(color: tokens.textSecondary);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppTextStyles.labelSm(color: interactiveAccent);
          }
          return AppTextStyles.labelSm(color: tokens.textSecondary);
        }),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: tokens.surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        textColor: tokens.textPrimary,
        iconColor: tokens.textPrimary,
        subtitleTextStyle: AppTextStyles.bodySm(color: tokens.textSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.primary,
          foregroundColor: tokens.textOnPrimary,
          disabledBackgroundColor: tokens.surfaceSecondary,
          disabledForegroundColor: tokens.textTertiary,
          iconColor: tokens.textOnPrimary,
          shape: const RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedFull,
          ),
          textStyle: AppTextStyles.labelInteractive(
            color: tokens.textOnPrimary,
          ),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.primary,
          foregroundColor: tokens.textOnPrimary,
          disabledBackgroundColor: tokens.surfaceSecondary,
          disabledForegroundColor: tokens.textTertiary,
          iconColor: tokens.textOnPrimary,
          shape: const RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedFull,
          ),
          textStyle: AppTextStyles.labelInteractive(
            color: tokens.textOnPrimary,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: interactiveAccent,
          iconColor: interactiveAccent,
          disabledForegroundColor: tokens.textTertiary,
          textStyle: AppTextStyles.labelInteractive(),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: tokens.textPrimary),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.primary,
        foregroundColor: tokens.textOnPrimary,
        elevation: 2,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.textPrimary,
          iconColor: tokens.textPrimary,
          disabledForegroundColor: tokens.textTertiary,
          side: BorderSide(color: tokens.border, width: 1.2),
          shape: const RoundedRectangleBorder(
            borderRadius: AppDimensions.roundedFull,
          ),
          textStyle: AppTextStyles.labelInteractive(color: tokens.textPrimary),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return tokens.textOnPrimary;
          }
          return tokens.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return tokens.primary;
          }
          return tokens.surfaceSecondary;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return tokens.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return tokens.primary;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(tokens.textOnPrimary),
        side: BorderSide(color: tokens.textSecondary, width: 1.5),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.primary;
          return tokens.textSecondary;
        }),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: interactiveAccent,
        unselectedLabelColor: tokens.textSecondary,
        indicatorColor: interactiveAccent,
        dividerColor: tokens.divider,
        labelStyle: AppTextStyles.labelInteractive(color: interactiveAccent),
        unselectedLabelStyle: AppTextStyles.labelMd(
          color: tokens.textSecondary,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: AppTextStyles.bodyMd(color: tokens.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppDimensions.roundedDefault,
          side: BorderSide(color: tokens.borderSubtle, width: 0.8),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.divider,
        thickness: 0.8,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSecondary,
        hintStyle: AppTextStyles.bodyLg(color: tokens.textSecondary),
        labelStyle: AppTextStyles.labelMd(color: tokens.textPrimary),
        floatingLabelStyle: AppTextStyles.labelMd(color: tokens.primary),
        helperStyle: AppTextStyles.caption(color: tokens.textSecondary),
        errorStyle: AppTextStyles.caption(color: tokens.error),
        counterStyle: AppTextStyles.caption(color: tokens.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        isDense: false,
        prefixIconColor: tokens.textSecondary,
        suffixIconColor: tokens.textSecondary,
        border: OutlineInputBorder(
          borderRadius: AppDimensions.roundedDefault,
          borderSide: BorderSide(color: tokens.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppDimensions.roundedDefault,
          borderSide: BorderSide(color: tokens.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppDimensions.roundedDefault,
          borderSide: BorderSide(color: tokens.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppDimensions.roundedDefault,
          borderSide: BorderSide(color: tokens.error),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.surfaceSecondary,
        selectedColor: tokens.primarySoft,
        labelStyle: AppTextStyles.labelMd(color: tokens.textPrimary),
        secondaryLabelStyle: AppTextStyles.labelMd(color: tokens.primary),
        deleteIconColor: tokens.textSecondary,
        side: BorderSide(color: tokens.borderSubtle),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: tokens.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AppTextStyles.headlineSm(color: tokens.textPrimary),
        contentTextStyle: AppTextStyles.bodyLg(color: tokens.textSecondary),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? tokens.surfaceElevated : tokens.textPrimary,
        contentTextStyle: AppTextStyles.labelInteractive(
          color: isDark ? tokens.textPrimary : tokens.surface,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 4,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.primary,
        linearTrackColor: tokens.surfaceSecondary,
        circularTrackColor: tokens.surfaceSecondary,
      ),
    );
  }
}

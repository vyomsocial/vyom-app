import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// Persisted ThemeMode controller for VYOM (Light, Dark, System).
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.light);
  static final ThemeController instance = ThemeController._();

  static const String _prefKey = 'vyom_theme_mode';

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      value = _decode(saved);
    } catch (_) {}
    _applySystemUi(value);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (value == mode) return;
    value = mode;
    _applySystemUi(mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, _encode(mode));
    } catch (_) {}
  }

  static ThemeMode _decode(String? raw) {
    switch (raw) {
      case 'dark':
        return ThemeMode.dark;
      case 'system':
        return ThemeMode.system;
      default:
        return ThemeMode.light;
    }
  }

  static String _encode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.light:
        return 'light';
    }
  }

  static void _applySystemUi(ThemeMode mode) {
    final bool isDark =
        mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    final tokens = isDark ? VyomColorTokens.dark : VyomColorTokens.light;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: tokens.surface,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
    );
  }

  // Contrast-safe adaptive helpers backed by centralized VyomColorTokens
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static VyomColorTokens tokens(BuildContext context) => context.vyomColors;

  static Color backgroundColor(BuildContext context) =>
      context.vyomColors.background;

  static Color cardColor(BuildContext context) => context.vyomColors.surface;

  static Color surfaceLow(BuildContext context) =>
      context.vyomColors.surfaceSecondary;

  static Color surfaceElevated(BuildContext context) =>
      context.vyomColors.surfaceElevated;

  static Color textColor(BuildContext context) =>
      context.vyomColors.textPrimary;

  static Color subtextColor(BuildContext context) =>
      context.vyomColors.textSecondary;

  static Color tertiaryTextColor(BuildContext context) =>
      context.vyomColors.textTertiary;

  static Color iconColor(BuildContext context) =>
      context.vyomColors.textPrimary;

  static Color borderColor(BuildContext context) => context.vyomColors.border;

  static Color borderSubtleColor(BuildContext context) =>
      context.vyomColors.borderSubtle;

  static Color dividerColor(BuildContext context) => context.vyomColors.divider;

  static Color accentColor(BuildContext context) =>
      context.vyomColors.interactiveAccent;

  static Color primarySoftColor(BuildContext context) =>
      context.vyomColors.primarySoft;

  static Color onPrimaryColor(BuildContext context) =>
      context.vyomColors.textOnPrimary;

  static Color successColor(BuildContext context) => context.vyomColors.success;

  static Color warningColor(BuildContext context) => context.vyomColors.warning;

  static Color errorColor(BuildContext context) => context.vyomColors.error;

  static Color infoColor(BuildContext context) => context.vyomColors.info;
}

import 'package:flutter/material.dart';

/// VYOM Semantic Color Tokens (`ThemeExtension`)
/// Centralized, WCAG 2.1 AA verified color system for Light & Dark themes.
/// Official Primary Brand Color: #326DBB.
@immutable
class VyomColorTokens extends ThemeExtension<VyomColorTokens> {
  final Brightness brightness;

  // Brand
  final Color primary;
  final Color primaryHover;
  final Color primaryPressed;
  final Color primarySoft;
  final Color secondaryAccent;

  // Backgrounds & Surfaces
  final Color background;
  final Color surface;
  final Color surfaceSecondary;
  final Color surfaceElevated;

  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textOnPrimary;

  // Borders & Dividers
  final Color border;
  final Color borderSubtle;
  final Color divider;

  // Semantic States
  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  const VyomColorTokens({
    required this.brightness,
    required this.primary,
    required this.primaryHover,
    required this.primaryPressed,
    required this.primarySoft,
    required this.secondaryAccent,
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textOnPrimary,
    required this.border,
    required this.borderSubtle,
    required this.divider,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  bool get isDark => brightness == Brightness.dark;

  /// Accessible foreground accent for text/icons on surface backgrounds.
  Color get interactiveAccent => isDark ? secondaryAccent : primary;

  static const VyomColorTokens light = VyomColorTokens(
    brightness: Brightness.light,
    primary: Color(0xFF326DBB),
    primaryHover: Color(0xFF285FA8),
    primaryPressed: Color(0xFF214F8C),
    primarySoft: Color(0xFFEAF1FA),
    secondaryAccent: Color(0xFF5B8ED0),
    background: Color(0xFFF7F9FC),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFF1F4F8),
    surfaceElevated: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF182334),
    textSecondary: Color(0xFF647184),
    textTertiary: Color(0xFF929DAD),
    textOnPrimary: Color(0xFFFFFFFF),
    border: Color(0xFFE5EAF1),
    borderSubtle: Color(0xFFF1F4F8),
    divider: Color(0xFFE9EDF3),
    success: Color(0xFF23845D),
    warning: Color(0xFFB7791F),
    error: Color(0xFFC04452),
    info: Color(0xFF326DBB),
  );

  static const VyomColorTokens dark = VyomColorTokens(
    brightness: Brightness.dark,
    primary: Color(0xFF326DBB),
    primaryHover: Color(0xFF477FC6),
    primaryPressed: Color(0xFF285FA8),
    primarySoft: Color(0xFF1D3553),
    secondaryAccent: Color(0xFF79A6DD),
    background: Color(0xFF10151D),
    surface: Color(0xFF171E29),
    surfaceSecondary: Color(0xFF1D2633),
    surfaceElevated: Color(0xFF242F3E),
    textPrimary: Color(0xFFF3F6FA),
    textSecondary: Color(0xFFB2BDCB),
    textTertiary: Color(0xFF8592A3),
    textOnPrimary: Color(0xFFFFFFFF),
    border: Color(0xFF303C4B),
    borderSubtle: Color(0xFF242F3E),
    divider: Color(0xFF283342),
    success: Color(0xFF64B88C),
    warning: Color(0xFFE2B35D),
    error: Color(0xFFE17D87),
    info: Color(0xFF79A6DD),
  );

  @override
  VyomColorTokens copyWith({
    Brightness? brightness,
    Color? primary,
    Color? primaryHover,
    Color? primaryPressed,
    Color? primarySoft,
    Color? secondaryAccent,
    Color? background,
    Color? surface,
    Color? surfaceSecondary,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textOnPrimary,
    Color? border,
    Color? borderSubtle,
    Color? divider,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
  }) {
    return VyomColorTokens(
      brightness: brightness ?? this.brightness,
      primary: primary ?? this.primary,
      primaryHover: primaryHover ?? this.primaryHover,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      primarySoft: primarySoft ?? this.primarySoft,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textOnPrimary: textOnPrimary ?? this.textOnPrimary,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      divider: divider ?? this.divider,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
    );
  }

  @override
  VyomColorTokens lerp(ThemeExtension<VyomColorTokens>? other, double t) {
    if (other is! VyomColorTokens) return this;
    return VyomColorTokens(
      brightness: t < 0.5 ? brightness : other.brightness,
      primary: Color.lerp(primary, other.primary, t)!,
      primaryHover: Color.lerp(primaryHover, other.primaryHover, t)!,
      primaryPressed: Color.lerp(primaryPressed, other.primaryPressed, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSecondary: Color.lerp(
        surfaceSecondary,
        other.surfaceSecondary,
        t,
      )!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      textOnPrimary: Color.lerp(textOnPrimary, other.textOnPrimary, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

/// Ergonomic BuildContext access to VYOM's semantic color tokens.
extension VyomThemeContext on BuildContext {
  VyomColorTokens get vyomColors {
    final ext = Theme.of(this).extension<VyomColorTokens>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? VyomColorTokens.dark
        : VyomColorTokens.light;
  }

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

/// VYOM Design Tokens — Centralized Light & Dark Palette (#326DBB Primary)
abstract class AppColors {
  // Light Theme Tokens
  static const Color primary = Color(0xFF326DBB);
  static const Color primaryHover = Color(0xFF285FA8);
  static const Color primaryPressed = Color(0xFF214F8C);
  static const Color primaryLight = Color(0xFF5B8ED0);
  static const Color primarySoft = Color(0xFFEAF1FA);
  static const Color primarySubtle = Color(0xFFF2F6FC);
  static const Color secondaryAccent = primaryLight;

  static const Color background = Color(0xFFF7F9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF1F4F8);
  static const Color surfaceElevated = Color(0xFFFFFFFF);

  static const Color textPrimary = Color(0xFF182334);
  static const Color textSecondary = Color(0xFF647184);
  static const Color textTertiary = Color(0xFF929DAD);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  static const Color border = Color(0xFFE5EAF1);
  static const Color borderSubtle = Color(0xFFF1F4F8);
  static const Color divider = Color(0xFFE9EDF3);

  static const Color success = Color(0xFF23845D);
  static const Color warning = Color(0xFFB7791F);
  static const Color error = Color(0xFFC04452);
  static const Color info = Color(0xFF326DBB);

  // Dark Theme Tokens
  static const Color darkBackground = Color(0xFF10151D);
  static const Color darkSurface = Color(0xFF171E29);
  static const Color darkSurfaceSecondary = Color(0xFF1D2633);
  static const Color darkSurfaceElevated = Color(0xFF242F3E);

  static const Color darkPrimary = Color(0xFF326DBB);
  static const Color darkPrimaryHover = Color(0xFF477FC6);
  static const Color darkPrimaryPressed = Color(0xFF285FA8);
  static const Color darkPrimaryLight = Color(0xFF79A6DD);
  static const Color darkPrimarySoft = Color(0xFF1D3553);
  static const Color darkSecondaryAccent = darkPrimaryLight;

  static const Color darkTextPrimary = Color(0xFFF3F6FA);
  static const Color darkTextSecondary = Color(0xFFB2BDCB);
  static const Color darkTextTertiary = Color(0xFF8592A3);
  static const Color darkTextOnPrimary = Color(0xFFFFFFFF);

  static const Color darkBorder = Color(0xFF303C4B);
  static const Color darkBorderSubtle = Color(0xFF242F3E);
  static const Color darkDivider = Color(0xFF283342);

  static const Color darkSuccess = Color(0xFF64B88C);
  static const Color darkWarning = Color(0xFFE2B35D);
  static const Color darkError = Color(0xFFE17D87);
  static const Color darkInfo = Color(0xFF79A6DD);

  // Legacy-named aliases mapped to the #326DBB palette for backward compatibility
  static const Color surfaceDim = border;
  static const Color surfaceBright = surface;
  static const Color surfaceContainerLowest = surface;
  static const Color surfaceContainerLow = background;
  static const Color surfaceContainer = surfaceSecondary;
  static const Color surfaceContainerHigh = borderSubtle;
  static const Color surfaceContainerHighest = border;
  static const Color surfaceVariant = surfaceSecondary;

  static const Color onBackground = textPrimary;
  static const Color onSurface = textPrimary;
  static const Color onSurfaceVariant = textSecondary;
  static const Color inverseSurface = Color(0xFF182334);
  static const Color inverseOnSurface = Color(0xFFF3F6FA);

  static const Color onPrimary = textOnPrimary;
  static const Color primaryContainer = primaryHover;
  static const Color onPrimaryContainer = textOnPrimary;
  static const Color inversePrimary = darkPrimaryLight;

  static const Color secondary = primaryLight;
  static const Color onSecondary = textOnPrimary;
  static const Color secondaryContainer = primarySoft;
  static const Color onSecondaryContainer = primary;

  static const Color tertiary = textSecondary;
  static const Color onTertiary = textOnPrimary;
  static const Color tertiaryContainer = surfaceSecondary;
  static const Color onTertiaryContainer = textPrimary;

  static const Color primaryFixed = primarySoft;
  static const Color primaryFixedDim = darkPrimaryLight;
  static const Color onPrimaryFixed = primaryPressed;
  static const Color onPrimaryFixedVariant = primary;

  static const Color secondaryFixed = primarySoft;
  static const Color secondaryFixedDim = darkPrimaryLight;
  static const Color onSecondaryFixed = primaryPressed;
  static const Color onSecondaryFixedVariant = primaryHover;

  static const Color outline = textSecondary;
  static const Color outlineVariant = border;
  static const Color surfaceTint = primary;

  static const Color onError = textOnPrimary;
  static const Color errorContainer = Color(0xFFF9E5E7);
  static const Color onErrorContainer = Color(0xFF7A1F2B);

  static const Color darkSurfaceContainer = darkSurfaceSecondary;
  static const Color darkSurfaceContainerHigh = darkSurfaceElevated;
  static const Color darkOnSurface = darkTextPrimary;
  static const Color darkOnSurfaceVariant = darkTextSecondary;

  static const Color luxuryBg = background;
  static const Color luxuryCard = surface;
  static const Color luxurySecondaryBg = surfaceSecondary;
  static const Color primaryRose = primary;
  static const Color softRose = primarySoft;
  static const Color burgundyAccent = primaryHover;
  static const Color champagneGold = warning;
  static const Color primaryText = textPrimary;
  static const Color secondaryText = textSecondary;
  static const Color mutedText = textTertiary;
  static const Color luxuryBorder = border;
  static const Color successGreen = success;

  // Restrained Brand Gradients & Media Scrims
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, primaryHover],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient roseVelvetGradient = LinearGradient(
    colors: [primary, primaryHover],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  /// Media-only readability scrim for photography and video overlays.
  static const LinearGradient cardScrimGradient = LinearGradient(
    colors: [Colors.transparent, Color(0x4D10151D), Color(0xD910151D)],
    stops: [0.0, 0.45, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient glowGradient = LinearGradient(
    colors: [Color(0x1F326DBB), Color(0x0D285FA8), Colors.transparent],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}

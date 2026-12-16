import 'package:flutter/material.dart';

/// The shared typography scale used throughout VYOM.
///
/// Manrope is bundled with the app. Noto Sans Devanagari is registered as a
/// local fallback for Hindi and other Devanagari text.
abstract class AppTextStyles {
  static const String fontFamily = 'Manrope';
  static const List<String> fontFamilyFallback = <String>['NotoSansDevanagari'];

  static TextStyle _style({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    Color? color,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
  );

  /// Display and hero headings: compact, prominent and readable.
  static TextStyle displayHero({Color? color}) => _style(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.23,
    color: color,
  );

  static TextStyle displayHeroMobile({Color? color}) => _style(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: color,
  );

  static TextStyle headlineLg({Color? color}) => _style(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 1.23,
    color: color,
  );

  static TextStyle headlineLgMobile({Color? color}) => _style(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: color,
  );

  static TextStyle headlineMd({Color? color}) => _style(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.25,
    color: color,
  );

  static TextStyle headlineSm({Color? color}) => _style(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: color,
  );

  /// Section and app-bar title scale.
  static TextStyle titleSm({Color? color}) => _style(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: color,
  );

  static TextStyle titleMd({Color? color}) => _style(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: color,
  );

  /// Comfortable body text. Use for chat, feed descriptions and legal copy.
  static TextStyle bodyLg({Color? color}) => _style(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: color,
  );

  static TextStyle bodyMd({Color? color}) => _style(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: color,
  );

  static TextStyle bodySm({Color? color}) => _style(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: color,
  );

  static TextStyle labelCaps({Color? color}) => _style(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: 0.35,
    color: color,
  );

  static TextStyle labelInteractive({Color? color}) => _style(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.35,
    color: color,
  );

  static TextStyle labelMd({Color? color}) => _style(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.35,
    color: color,
  );

  static TextStyle caption({Color? color}) => _style(
    fontSize: 11,
    fontWeight: FontWeight.w400,
    height: 1.3,
    color: color,
  );

  static TextStyle labelSm({Color? color}) => _style(
    fontSize: 10.5,
    fontWeight: FontWeight.w500,
    height: 1.3,
    color: color,
  );

  /// Default Material text roles keep unstyled text aligned to the same scale.
  static TextTheme textTheme({
    required Color primary,
    required Color secondary,
  }) => TextTheme(
    displayLarge: _style(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      height: 1.23,
      color: primary,
    ),
    displayMedium: _style(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: primary,
    ),
    displaySmall: _style(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: primary,
    ),
    headlineLarge: _style(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: primary,
    ),
    headlineMedium: _style(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: primary,
    ),
    headlineSmall: _style(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: primary,
    ),
    titleLarge: _style(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: primary,
    ),
    titleMedium: _style(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: primary,
    ),
    titleSmall: _style(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: primary,
    ),
    bodyLarge: _style(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: primary,
    ),
    bodyMedium: _style(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.5,
      color: primary,
    ),
    bodySmall: _style(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: secondary,
    ),
    labelLarge: _style(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.35,
      color: primary,
    ),
    labelMedium: _style(
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 1.35,
      color: secondary,
    ),
    labelSmall: _style(
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: secondary,
    ),
  );
}

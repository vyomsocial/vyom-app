import 'package:flutter/material.dart';

/// VYOM Dimensions, Radii, Margins & Gutters
/// Faithful to the 4pt/8pt rhythm defined in Google Stitch Velvet & Rose specifications.
abstract class AppDimensions {
  // Spacing Rhythm
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 40.0;

  // Layout Gutters & Margins
  static const double gutter = 16.0;
  static const double margin = 20.0;
  static const double navBarHeight = 72.0;
  static const double appBarHeight = 52.0;

  // Corner Radii
  static const double radiusSm = 8.0;
  static const double radiusDefault = 16.0;
  static const double radiusMd = 24.0;
  static const double radiusLg = 32.0;
  static const double radiusXl = 48.0;
  static const double radiusFull = 9999.0;

  // BorderRadius objects
  static const BorderRadius roundedSm = BorderRadius.all(
    Radius.circular(radiusSm),
  );
  static const BorderRadius roundedDefault = BorderRadius.all(
    Radius.circular(radiusDefault),
  );
  static const BorderRadius roundedMd = BorderRadius.all(
    Radius.circular(radiusMd),
  );
  static const BorderRadius roundedLg = BorderRadius.all(
    Radius.circular(radiusLg),
  );
  static const BorderRadius roundedXl = BorderRadius.all(
    Radius.circular(radiusXl),
  );
  static const BorderRadius roundedFull = BorderRadius.all(
    Radius.circular(radiusFull),
  );

  // Elevation Box Shadows (Refined dual-layer ambient depth)
  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0D182334), blurRadius: 14, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x06326DBB), blurRadius: 6, offset: Offset(0, 1)),
  ];

  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x14182334), blurRadius: 18, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x08326DBB), blurRadius: 8, offset: Offset(0, 2)),
  ];

  static const List<BoxShadow> roseGlowShadow = [
    BoxShadow(color: Color(0x18326DBB), blurRadius: 16, offset: Offset(0, 6)),
  ];

  static const List<BoxShadow> floatingActionShadow = [
    BoxShadow(color: Color(0x1A182334), blurRadius: 20, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x0A182334), blurRadius: 6, offset: Offset(0, 2)),
  ];
}

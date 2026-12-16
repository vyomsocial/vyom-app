import 'package:flutter/material.dart';

import '../../constants/asset_constants.dart';

/// VYOM Brand Logo widget rendering the bundled official logo artwork.
class VyomBrandLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final bool wordmarkOnly;

  const VyomBrandLogo({
    super.key,
    this.size = 34,
    this.showWordmark = false,
    this.wordmarkOnly = false,
  });

  Widget _buildLogoImage({BoxFit fit = BoxFit.contain}) {
    return Image.asset(AssetConstants.logo, fit: fit, semanticLabel: 'VYOM');
  }

  @override
  Widget build(BuildContext context) {
    if (wordmarkOnly) {
      final imageHeight = size + 2;
      final imageWidth = imageHeight * 3.28;
      const wordmarkWidthFactor = 0.56;
      return SizedBox(
        width: imageWidth * wordmarkWidthFactor,
        height: imageHeight,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: -imageWidth * (1 - wordmarkWidthFactor),
                top: 0,
                width: imageWidth,
                height: imageHeight,
                child: _buildLogoImage(),
              ),
            ],
          ),
        ),
      );
    }

    if (showWordmark) {
      final imageHeight = size + 2;
      return SizedBox(
        width: imageHeight * 3.28,
        height: imageHeight,
        child: _buildLogoImage(),
      );
    }

    const markWidthFactor = 0.42;
    final imageWidth = size / markWidthFactor;
    final imageHeight = imageWidth / 3.28;
    return SizedBox(
      width: size,
      height: size,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          maxWidth: imageWidth,
          minHeight: 0,
          maxHeight: imageHeight,
          child: SizedBox(
            width: imageWidth,
            height: imageHeight,
            child: _buildLogoImage(),
          ),
        ),
      ),
    );
  }
}

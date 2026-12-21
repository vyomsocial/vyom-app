import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Shared metallic gold palette and reusable badge widgets for the official
/// VYOM profile (`vyomempire@gmail.com`).
class VyomOfficialTheme {
  VyomOfficialTheme._();

  static const Color goldBright = Color(0xFFFFE066);
  static const Color goldPrimary = Color(0xFFD4AF37);
  static const Color goldDeep = Color(0xFF996515);
  static const Color goldDarkBg = Color(0xFF1E1709);

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFFF1A8),
      Color(0xFFFFD700),
      Color(0xFFD4AF37),
      Color(0xFF996515),
    ],
  );

  static const SweepGradient goldAvatarRingGradient = SweepGradient(
    colors: [
      Color(0xFFD4AF37),
      Color(0xFFFFF1A8),
      Color(0xFFFFD700),
      Color(0xFF996515),
      Color(0xFFD4AF37),
    ],
  );
}

/// Renders either the standard verified checkmark or the metallic golden
/// official VYOM checkmark (and optional `"VYOM OFFICIAL"` pill).
class VyomVerificationBadge extends StatelessWidget {
  final bool isVerified;
  final bool isOfficial;
  final bool isPremium;
  final double size;
  final bool showOfficialLabel;
  final Color? standardColor;

  const VyomVerificationBadge({
    super.key,
    required this.isVerified,
    this.isOfficial = false,
    this.isPremium = false,
    this.size = 16,
    this.showOfficialLabel = false,
    this.standardColor,
  });

  @override
  Widget build(BuildContext context) {
    if (isOfficial) {
      return _buildGoldBadge();
    }

    if (isVerified) {
      return Icon(
        Icons.verified_rounded,
        size: size,
        color: standardColor ?? context.vyomColors.primary,
      );
    }

    if (isPremium && showOfficialLabel) {
      return VyomOfficialPill(label: 'VYOM PREMIUM');
    }

    return const SizedBox.shrink();
  }

  Widget _buildGoldBadge() {
    final goldTick = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: VyomOfficialTheme.goldPrimary.withValues(alpha: 0.45),
            blurRadius: size * 0.45,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) =>
            VyomOfficialTheme.goldGradient.createShader(bounds),
        child: Icon(Icons.verified_rounded, size: size, color: Colors.white),
      ),
    );

    if (!showOfficialLabel) return goldTick;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        goldTick,
        const SizedBox(width: 6),
        const VyomOfficialPill(label: 'VYOM OFFICIAL'),
      ],
    );
  }
}

/// Compact metallic-gold `"VYOM OFFICIAL"` pill badge.
class VyomOfficialPill extends StatelessWidget {
  final String label;
  final bool compact;

  const VyomOfficialPill({
    super.key,
    this.label = 'VYOM OFFICIAL',
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2B200B), Color(0xFF171105)],
        ),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: VyomOfficialTheme.goldPrimary.withValues(alpha: 0.85),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: VyomOfficialTheme.goldPrimary.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) =>
                VyomOfficialTheme.goldGradient.createShader(bounds),
            child: Icon(
              Icons.workspace_premium_rounded,
              size: compact ? 11 : 13,
              color: Colors.white,
            ),
          ),
          SizedBox(width: compact ? 3 : 5),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) =>
                VyomOfficialTheme.goldGradient.createShader(bounds),
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 9.5 : 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

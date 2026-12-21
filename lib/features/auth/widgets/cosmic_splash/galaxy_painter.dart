import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cosmic_particle.dart';

/// Mathematically renders a tilted spiral galaxy with layered nebula clouds
/// and a luminous violet-white core in the upper viewport.
class GalaxyPainter extends CustomPainter {
  final double rotationProgress;
  final double glowProgress;
  final bool reduceMotion;
  final bool centered;
  final bool lightSurface;

  GalaxyPainter({
    required this.rotationProgress,
    required this.glowProgress,
    required this.reduceMotion,
    this.centered = false,
    this.lightSurface = false,
  });

  final Paint _nebulaPaint = Paint()..style = PaintingStyle.fill;
  final Paint _particlePaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = centered
        ? size.center(Offset.zero)
        : Offset(size.width * 0.52, size.height * 0.185);
    final maxRadius = centered
        ? math.min(size.width * 0.46, size.height * 0.42)
        : math.min(size.width * 0.46, size.height * 0.24);
    final breath = reduceMotion
        ? 1.0
        : 0.92 + 0.08 * math.sin(glowProgress * 2 * math.pi);
    final rot = reduceMotion ? 0.0 : rotationProgress * 2 * math.pi;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    // Perspective tilt for cinematic spiral depth
    canvas.rotate(-0.28);
    canvas.scale(1.0, centered ? 0.62 : 0.46);

    // Outer violet-blue nebula halo
    final haloRect = Rect.fromCircle(
      center: Offset.zero,
      radius: maxRadius * 1.15,
    );
    _nebulaPaint.shader = RadialGradient(
      colors: lightSurface
          ? [
              const Color(0xFF6D4AFF).withValues(alpha: 0.24 * breath),
              const Color(0xFF326DBB).withValues(alpha: 0.16 * breath),
              const Color(0xFF38BDF8).withValues(alpha: 0.08 * breath),
              Colors.transparent,
            ]
          : [
              CosmicPalette.electricViolet.withValues(alpha: 0.24 * breath),
              CosmicPalette.primaryPurple.withValues(alpha: 0.18 * breath),
              CosmicPalette.electricBlue.withValues(alpha: 0.08 * breath),
              Colors.transparent,
            ],
      stops: const [0.0, 0.36, 0.68, 1.0],
    ).createShader(haloRect);
    canvas.drawCircle(Offset.zero, maxRadius * 1.15, _nebulaPaint);

    if (lightSurface) {
      // Subtle lavender, violet, brand blue, and turquoise orbits framing the centered logo
      const orbitConfigs = [
        (
          radiusFactor: 0.54,
          tilt: 0.16,
          speed: 1.6,
          phaseOffset: 0.5,
          color: Color(0xFF06B6D4), // Turquoise
          planetRadius: 4.4,
          alpha: 0.26,
          hasRing: false,
          hasMoon: false,
        ),
        (
          radiusFactor: 0.72,
          tilt: -0.22,
          speed: 1.15,
          phaseOffset: 2.2,
          color: Color(0xFF326DBB), // Brand blue
          planetRadius: 5.8,
          alpha: 0.30,
          hasRing: false,
          hasMoon: true,
        ),
        (
          radiusFactor: 0.88,
          tilt: 0.20,
          speed: -0.85,
          phaseOffset: 4.1,
          color: Color(0xFFA78BFA), // Lavender
          planetRadius: 5.0,
          alpha: 0.24,
          hasRing: false,
          hasMoon: false,
        ),
        (
          radiusFactor: 1.04,
          tilt: -0.14,
          speed: 0.65,
          phaseOffset: 1.1,
          color: Color(0xFF7C3AED), // Violet
          planetRadius: 6.8,
          alpha: 0.22,
          hasRing: true,
          hasMoon: false,
        ),
      ];
      for (final orbit in orbitConfigs) {
        canvas.save();
        canvas.rotate(orbit.tilt);
        final r = maxRadius * orbit.radiusFactor;
        final ringPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25
          ..color = orbit.color.withValues(alpha: orbit.alpha * breath);
        canvas.drawCircle(Offset.zero, r, ringPaint);

        // Orbiting planet with soft atmospheric halo
        final angle = rot * orbit.speed + orbit.phaseOffset;
        final planetPos = Offset(math.cos(angle) * r, math.sin(angle) * r);
        final haloPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = orbit.color.withValues(alpha: 0.22 * breath);
        canvas.drawCircle(planetPos, orbit.planetRadius * 2.1, haloPaint);

        // Shaded 3D-like planet sphere
        final spherePaint = Paint()
          ..shader =
              RadialGradient(
                center: const Alignment(-0.35, -0.35),
                colors: [
                  Colors.white.withValues(alpha: 0.92),
                  orbit.color,
                  orbit.color.withValues(alpha: 0.85),
                ],
                stops: const [0.0, 0.45, 1.0],
              ).createShader(
                Rect.fromCircle(center: planetPos, radius: orbit.planetRadius),
              );
        canvas.drawCircle(planetPos, orbit.planetRadius, spherePaint);

        // Tilted Saturn-style ring for outer gas giant
        if (orbit.hasRing) {
          canvas.save();
          canvas.translate(planetPos.dx, planetPos.dy);
          canvas.rotate(-0.42);
          final saturnRing = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFFA78BFA).withValues(alpha: 0.82);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: orbit.planetRadius * 3.4,
              height: orbit.planetRadius * 1.15,
            ),
            saturnRing,
          );
          canvas.restore();
        }

        // Orbiting moon around the blue planet
        if (orbit.hasMoon) {
          final moonAngle = rot * 4.2;
          final moonPos = Offset(
            planetPos.dx + math.cos(moonAngle) * (orbit.planetRadius * 2.1),
            planetPos.dy + math.sin(moonAngle) * (orbit.planetRadius * 2.1),
          );
          canvas.drawCircle(
            moonPos,
            2.1,
            Paint()..color = const Color(0xFF94A3B8),
          );
        }
        canvas.restore();
      }
    }

    // Rotating spiral arm particles
    canvas.save();
    canvas.rotate(rot);

    // Secondary subtle nebula wisps along major arms
    for (var arm = 0; arm < 2; arm++) {
      final armAngle = arm * math.pi;
      final wispCenter = Offset(
        math.cos(armAngle + 0.6) * maxRadius * 0.34,
        math.sin(armAngle + 0.6) * maxRadius * 0.34,
      );
      final wispRect = Rect.fromCircle(
        center: wispCenter,
        radius: maxRadius * 0.46,
      );
      _nebulaPaint.shader = RadialGradient(
        colors: [
          (arm == 0
                  ? (lightSurface
                        ? const Color(0xFF7C3AED)
                        : CosmicPalette.neonPurple)
                  : (lightSurface
                        ? const Color(0xFF2563EB)
                        : CosmicPalette.electricBlue))
              .withValues(alpha: (lightSurface ? 0.20 : 0.14) * breath),
          Colors.transparent,
        ],
      ).createShader(wispRect);
      canvas.drawCircle(wispCenter, maxRadius * 0.46, _nebulaPaint);
    }

    final particles = CosmicSceneData.instance.galaxyParticles;
    for (var i = 0; i < particles.length; i++) {
      final p = particles[i];
      final r = p.normalizedRadius * maxRadius;
      final px = math.cos(p.angle) * r;
      final py = math.sin(p.angle) * r;
      final particleColor = lightSurface
          ? (i % 9 == 0
                ? const Color(0xFF06B6D4)
                : p.color == CosmicPalette.whiteText
                ? const Color(0xFF326DBB)
                : p.color)
          : p.color;
      _particlePaint.color = particleColor.withValues(
        alpha:
            (lightSurface ? math.min(0.68, p.opacity * 0.72) : p.opacity) *
            breath,
      );
      canvas.drawCircle(
        Offset(px, py),
        lightSurface ? p.size * 1.12 : p.size,
        _particlePaint,
      );
    }
    canvas.restore();

    // Soft luminous center halo keeping the centered original VYOM logo crisp
    final coreRect = Rect.fromCircle(
      center: Offset.zero,
      radius: maxRadius * (lightSurface ? 0.56 : 0.36),
    );
    _nebulaPaint.shader = RadialGradient(
      colors: lightSurface
          ? [
              const Color(0xFFFFFFFF).withValues(alpha: 0.96),
              const Color(0xFFFFFFFF).withValues(alpha: 0.86),
              const Color(0xFFEDE9FE).withValues(alpha: 0.36 * breath),
              const Color(0xFF326DBB).withValues(alpha: 0.14 * breath),
              Colors.transparent,
            ]
          : [
              CosmicPalette.whiteText.withValues(alpha: 0.92 * breath),
              CosmicPalette.neonPurple.withValues(alpha: 0.58 * breath),
              CosmicPalette.electricViolet.withValues(alpha: 0.22 * breath),
              Colors.transparent,
            ],
      stops: lightSurface
          ? const [0.0, 0.38, 0.62, 0.82, 1.0]
          : const [0.0, 0.24, 0.56, 1.0],
    ).createShader(coreRect);
    canvas.drawCircle(
      Offset.zero,
      maxRadius * (lightSurface ? 0.56 : 0.36),
      _nebulaPaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GalaxyPainter oldDelegate) {
    return oldDelegate.rotationProgress != rotationProgress ||
        oldDelegate.glowProgress != glowProgress ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.centered != centered ||
        oldDelegate.lightSurface != lightSurface;
  }
}

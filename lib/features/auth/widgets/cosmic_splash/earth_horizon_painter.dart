import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cosmic_particle.dart';

/// Programmatically draws a curved Earth horizon at the bottom viewport with
/// a blue-cyan atmospheric rim, drifting procedural clouds, and night-side city lights.
class EarthHorizonPainter extends CustomPainter {
  final double cloudProgress;
  final double glowProgress;
  final bool reduceMotion;

  EarthHorizonPainter({
    required this.cloudProgress,
    required this.glowProgress,
    required this.reduceMotion,
  });

  final Paint _atmospherePaint = Paint()..style = PaintingStyle.fill;
  final Paint _surfacePaint = Paint()..style = PaintingStyle.fill;
  final Paint _rimPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _cloudPaint = Paint()..style = PaintingStyle.fill;
  final Paint _lightPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.max(size.width * 1.18, size.height * 0.72);
    final visibleHeight = size.height * 0.165;
    final center = Offset(
      size.width * 0.5,
      size.height - visibleHeight + radius,
    );

    final glowPulse = reduceMotion
        ? 1.0
        : 0.88 + 0.12 * math.sin(glowProgress * 2 * math.pi);

    // Outer atmospheric scatter halo above the horizon
    final haloRadius = radius + 36;
    final haloRect = Rect.fromCircle(center: center, radius: haloRadius);
    _atmospherePaint.shader = RadialGradient(
      colors: [
        Colors.transparent,
        CosmicPalette.electricBlue.withValues(alpha: 0.0),
        CosmicPalette.cyanGlow.withValues(alpha: 0.24 * glowPulse),
        CosmicPalette.electricBlue.withValues(alpha: 0.14 * glowPulse),
        Colors.transparent,
      ],
      stops: const [0.0, 0.82, 0.91, 0.96, 1.0],
    ).createShader(haloRect);
    canvas.drawCircle(center, haloRadius, _atmospherePaint);

    // Clip planetary interior for surface, clouds, and night-side city lights
    canvas.save();
    final planetPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    canvas.clipPath(planetPath);

    // Dark planetary night-side surface gradient
    final surfaceRect = Rect.fromCircle(center: center, radius: radius);
    _surfacePaint.shader = RadialGradient(
      center: const Alignment(0.0, -0.82),
      radius: 0.95,
      colors: const [
        Color(0xFF0E2554),
        Color(0xFF081433),
        Color(0xFF04091B),
        CosmicPalette.deepSpace,
      ],
      stops: const [0.0, 0.22, 0.52, 1.0],
    ).createShader(surfaceRect);
    canvas.drawCircle(center, radius, _surfacePaint);

    // Procedural drifting cloud bands along the upper planetary curvature
    final shift = reduceMotion ? 0.0 : (cloudProgress - 0.5) * 0.12;
    for (var band = 0; band < 3; band++) {
      final bandAngle = -math.pi / 2 + (-0.18 + band * 0.18) + shift;
      final dist = radius - (16.0 + band * 14.0);
      final cx = center.dx + math.cos(bandAngle) * dist;
      final cy = center.dy + math.sin(bandAngle) * dist;
      final cloudRect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: size.width * (0.42 - band * 0.05),
        height: 22.0 + band * 4.0,
      );
      _cloudPaint.shader = RadialGradient(
        colors: [
          CosmicPalette.cyanGlow.withValues(alpha: 0.12 - band * 0.025),
          Colors.transparent,
        ],
      ).createShader(cloudRect);
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(bandAngle + math.pi / 2);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: cloudRect.width,
          height: cloudRect.height,
        ),
        _cloudPaint,
      );
      canvas.restore();
    }

    // Deterministic night-side city light clusters
    final lights = CosmicSceneData.instance.cityLights;
    final lightPhase = reduceMotion ? 0.0 : glowProgress * 2 * math.pi;
    for (var i = 0; i < lights.length; i++) {
      final l = lights[i];
      final a = -math.pi / 2 + l.angle;
      final d = radius * (1.0 - l.radialDepth);
      final lx = center.dx + math.cos(a) * d;
      final ly = center.dy + math.sin(a) * d;
      if (ly > size.height + 4) continue;

      final shimmer = reduceMotion
          ? 1.0
          : 0.72 + 0.28 * math.sin(lightPhase + l.phase);
      final alpha = (l.intensity * shimmer).clamp(0.15, 0.9);
      _lightPaint.color = l.color.withValues(alpha: alpha);
      canvas.drawCircle(Offset(lx, ly), l.radius, _lightPaint);
    }

    canvas.restore();

    // Crisp luminous cyan-blue atmospheric rim arc
    final rimRect = Rect.fromCircle(center: center, radius: radius);
    _rimPaint
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Colors.transparent,
          CosmicPalette.electricBlue.withValues(alpha: 0.75 * glowPulse),
          CosmicPalette.cyanGlow.withValues(alpha: 0.95 * glowPulse),
          CosmicPalette.electricBlue.withValues(alpha: 0.75 * glowPulse),
          Colors.transparent,
        ],
        stops: const [0.12, 0.34, 0.5, 0.66, 0.88],
      ).createShader(rimRect)
      ..strokeWidth = 2.6;
    canvas.drawArc(rimRect, -math.pi * 0.72, math.pi * 0.44, false, _rimPaint);
  }

  @override
  bool shouldRepaint(covariant EarthHorizonPainter oldDelegate) {
    return oldDelegate.cloudProgress != cloudProgress ||
        oldDelegate.glowProgress != glowProgress ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}

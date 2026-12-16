import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cosmic_particle.dart';

/// Draws the deep-space background gradient and deterministic twinkling starfield.
class StarFieldPainter extends CustomPainter {
  final double ambientProgress;
  final bool reduceMotion;

  StarFieldPainter({required this.ambientProgress, required this.reduceMotion});

  final Paint _bgPaint = Paint();
  final Paint _starPaint = Paint()..style = PaintingStyle.fill;
  final Paint _flarePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    _bgPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        CosmicPalette.deepSpace,
        CosmicPalette.secondarySpace,
        Color(0xFF0A0622),
        CosmicPalette.deepSpace,
      ],
      stops: [0.0, 0.35, 0.72, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, _bgPaint);

    final phase = reduceMotion ? 0.0 : ambientProgress * 2 * math.pi;
    final stars = CosmicSceneData.instance.stars;

    for (var i = 0; i < stars.length; i++) {
      final s = stars[i];
      final dx =
          (s.nx +
              (reduceMotion
                  ? 0.0
                  : math.sin(phase + s.phaseOffset) * s.driftX)) *
          size.width;
      final dy =
          (s.ny +
              (reduceMotion
                  ? 0.0
                  : math.cos(phase + s.phaseOffset) * s.driftY)) *
          size.height;

      final twinkle = reduceMotion
          ? 1.0
          : 0.55 + 0.45 * math.sin(phase * s.twinkleSpeed + s.phaseOffset);
      final opacity = (s.baseOpacity * twinkle).clamp(0.08, 0.95);

      _starPaint.color = s.tint.withValues(alpha: opacity);
      canvas.drawCircle(Offset(dx, dy), s.radius, _starPaint);

      // Subtle cross-flare on hero stars only
      if (s.radius > 1.75) {
        final arm = s.radius * 2.4;
        _flarePaint
          ..color = s.tint.withValues(alpha: opacity * 0.42)
          ..strokeWidth = 0.7;
        canvas.drawLine(
          Offset(dx - arm, dy),
          Offset(dx + arm, dy),
          _flarePaint,
        );
        canvas.drawLine(
          Offset(dx, dy - arm),
          Offset(dx, dy + arm),
          _flarePaint,
        );
      }
    }

    // Infrequent, ultra-subtle shooting star streak in the upper sky
    if (!reduceMotion && ambientProgress > 0.76 && ambientProgress < 0.88) {
      final t = (ambientProgress - 0.76) / 0.12;
      final fade = math.sin(t * math.pi);
      final start = Offset(
        size.width * (0.18 + t * 0.24),
        size.height * (0.09 + t * 0.09),
      );
      final tail = Offset(start.dx - 38, start.dy - 15);
      _flarePaint
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            CosmicPalette.whiteText.withValues(alpha: 0.55 * fade),
          ],
        ).createShader(Rect.fromPoints(tail, start))
        ..strokeWidth = 1.25;
      canvas.drawLine(tail, start, _flarePaint);
      _flarePaint.shader = null;
    }
  }

  @override
  bool shouldRepaint(covariant StarFieldPainter oldDelegate) {
    return oldDelegate.ambientProgress != ambientProgress ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}

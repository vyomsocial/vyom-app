import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Creates a quiet, light-surface star field and fine orbital paths for splash.
class LightUniversePainter extends CustomPainter {
  final double progress;
  final double backgroundOpacity;
  final double starsOpacity;
  final double orbitOpacity;
  final bool reduceMotion;

  LightUniversePainter({
    required this.progress,
    required this.reduceMotion,
    this.backgroundOpacity = 1.0,
    this.starsOpacity = 1.0,
    this.orbitOpacity = 1.0,
  });

  static final List<_UniverseStar> _stars = _createStars();

  static List<_UniverseStar> _createStars() {
    final random = math.Random(24107);
    const colors = [
      Color(0xFF326DBB), // Brand blue
      Color(0xFF7C3AED), // Violet
      Color(0xFFA78BFA), // Lavender
      Color(0xFF06B6D4), // Turquoise
      Color(0xFF64748B), // Soft slate
    ];
    return List<_UniverseStar>.generate(
      84,
      (index) => _UniverseStar(
        x: random.nextDouble(),
        y: random.nextDouble(),
        radius: index % 13 == 0
            ? 1.55 + random.nextDouble() * 0.75
            : 0.55 + random.nextDouble() * 0.75,
        phase: random.nextDouble() * math.pi * 2,
        tint: colors[index % colors.length],
      ),
      growable: false,
    );
  }

  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    if (backgroundOpacity > 0) {
      _paint.shader = RadialGradient(
        center: const Alignment(0, -0.06),
        radius: 0.92,
        colors: [
          const Color(0xFF326DBB).withValues(alpha: 0.06 * backgroundOpacity),
          const Color(0xFFA78BFA).withValues(alpha: 0.05 * backgroundOpacity),
          const Color(0xFF2DD4BF).withValues(alpha: 0.03 * backgroundOpacity),
          Colors.transparent,
        ],
        stops: const [0, 0.42, 0.72, 1],
      ).createShader(bounds);
      canvas.drawRect(bounds, _paint);
      _paint.shader = null;
    }

    final phase = reduceMotion ? 0.0 : progress * math.pi * 2;
    final starPaint = Paint()..style = PaintingStyle.fill;
    if (starsOpacity > 0) {
      for (var i = 0; i < _stars.length; i++) {
        final star = _stars[i];
        final drift = reduceMotion ? 0.0 : math.sin(phase + star.phase);
        final twinkle =
            (reduceMotion
                ? 0.52
                : 0.28 + 0.24 * math.sin(phase * 1.5 + star.phase)) *
            starsOpacity;
        final point = Offset(
          (star.x + drift * 0.0025) * size.width,
          (star.y + drift * 0.0018) * size.height,
        );
        starPaint.color = star.tint.withValues(alpha: twinkle);
        canvas.drawCircle(point, star.radius, starPaint);

        if (star.radius > 1.6) {
          final flare = star.radius * 2.1;
          starPaint
            ..color = star.tint.withValues(alpha: twinkle * 0.36)
            ..strokeWidth = 0.7
            ..style = PaintingStyle.stroke;
          canvas.drawLine(
            Offset(point.dx - flare, point.dy),
            Offset(point.dx + flare, point.dy),
            starPaint,
          );
          canvas.drawLine(
            Offset(point.dx, point.dy - flare),
            Offset(point.dx, point.dy + flare),
            starPaint,
          );
          starPaint.style = PaintingStyle.fill;
        }
      }
    }

    if (orbitOpacity > 0) {
      final center = Offset(size.width * 0.5, size.height * 0.46);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-0.24);
      final orbitPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = const Color(0xFF326DBB)
            .withValues(alpha: 0.11 * orbitOpacity);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width * 0.92,
          height: size.height * 0.30,
        ),
        orbitPaint,
      );
      canvas.rotate(0.62);
      orbitPaint
        ..strokeWidth = 0.7
        ..color = const Color(0xFF7C3AED)
            .withValues(alpha: 0.08 * orbitOpacity);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: size.width * 0.76,
          height: size.height * 0.22,
        ),
        orbitPaint,
      );
      if (!reduceMotion) {
        canvas.rotate(phase);
        final nodeCenter = Offset(size.width * 0.38, 0);
        starPaint
          ..color = const Color(0xFF06B6D4)
              .withValues(alpha: 0.32 * orbitOpacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawCircle(nodeCenter, 3.8, starPaint);
        starPaint
          ..maskFilter = null
          ..color = const Color(0xFF326DBB)
              .withValues(alpha: 0.85 * orbitOpacity);
        canvas.drawCircle(nodeCenter, 1.6, starPaint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant LightUniversePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.backgroundOpacity != backgroundOpacity ||
      oldDelegate.starsOpacity != starsOpacity ||
      oldDelegate.orbitOpacity != orbitOpacity ||
      oldDelegate.reduceMotion != reduceMotion;
}

class _UniverseStar {
  final double x;
  final double y;
  final double radius;
  final double phase;
  final Color tint;

  const _UniverseStar({
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
    required this.tint,
  });
}

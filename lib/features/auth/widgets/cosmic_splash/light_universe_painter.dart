import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Creates a quiet, light-surface star field and fine orbital paths for splash.
class LightUniversePainter extends CustomPainter {
  final double progress;
  final bool reduceMotion;

  LightUniversePainter({required this.progress, required this.reduceMotion});

  static final List<_UniverseStar> _stars = _createStars();

  static List<_UniverseStar> _createStars() {
    final random = math.Random(24107);
    const colors = [
      Color(0xFF326DBB),
      Color(0xFF7152C7),
      Color(0xFF48A6B5),
      Color(0xFF7585A2),
    ];
    return List<_UniverseStar>.generate(
      76,
      (index) => _UniverseStar(
        x: random.nextDouble(),
        y: random.nextDouble(),
        radius: index % 13 == 0
            ? 1.5 + random.nextDouble() * 0.8
            : 0.55 + random.nextDouble() * 0.8,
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
    _paint.shader = const RadialGradient(
      center: Alignment(0, -0.08),
      radius: 0.88,
      colors: [Color(0x16B9D4F4), Color(0x0CE8D9F7), Colors.transparent],
      stops: [0, 0.58, 1],
    ).createShader(bounds);
    canvas.drawRect(bounds, _paint);
    _paint.shader = null;

    final phase = reduceMotion ? 0.0 : progress * math.pi * 2;
    final starPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < _stars.length; i++) {
      final star = _stars[i];
      final drift = reduceMotion ? 0.0 : math.sin(phase + star.phase);
      final twinkle = reduceMotion
          ? 0.52
          : 0.30 + 0.22 * math.sin(phase * 1.5 + star.phase);
      final point = Offset(
        (star.x + drift * 0.0025) * size.width,
        (star.y + drift * 0.0018) * size.height,
      );
      starPaint.color = star.tint.withValues(alpha: twinkle);
      canvas.drawCircle(point, star.radius, starPaint);

      if (star.radius > 1.6) {
        final flare = star.radius * 2.1;
        starPaint
          ..color = star.tint.withValues(alpha: twinkle * 0.34)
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

    final center = Offset(size.width * 0.5, size.height * 0.47);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.24);
    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0x18326DBB);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.94,
        height: size.height * 0.32,
      ),
      orbitPaint,
    );
    canvas.rotate(0.62);
    orbitPaint
      ..strokeWidth = 0.65
      ..color = const Color(0x12764BC8);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size.width * 0.78,
        height: size.height * 0.24,
      ),
      orbitPaint,
    );
    if (!reduceMotion) {
      canvas.rotate(phase);
      final nodeCenter = Offset(size.width * 0.47, 0);
      starPaint
        ..color = const Color(0x50326DBB)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawCircle(nodeCenter, 4, starPaint);
      starPaint
        ..maskFilter = null
        ..color = const Color(0xFF5A8AC9);
      canvas.drawCircle(nodeCenter, 1.6, starPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LightUniversePainter oldDelegate) =>
      oldDelegate.progress != progress ||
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

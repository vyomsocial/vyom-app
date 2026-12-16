import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cosmic_particle.dart';

/// Pure-code vector painter for the VYOM V-emblem, rotating tilted orbit ring,
/// controlled outer glow, and luminous star accent.
class OrbitLogoPainter extends CustomPainter {
  final double orbitProgress;
  final double glowProgress;
  final bool reduceMotion;

  OrbitLogoPainter({
    required this.orbitProgress,
    required this.glowProgress,
    required this.reduceMotion,
  });

  final Paint _glowPaint = Paint()..style = PaintingStyle.fill;
  final Paint _orbitBackPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _orbitFrontPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _vFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _vStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final Paint _starPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = math.min(size.width, size.height);
    final pulse = reduceMotion
        ? 1.0
        : 0.90 + 0.10 * math.sin(glowProgress * 2 * math.pi);

    // Controlled ambient glow behind emblem
    final glowRect = Rect.fromCircle(center: center, radius: unit * 0.52);
    _glowPaint.shader = RadialGradient(
      colors: [
        CosmicPalette.electricViolet.withValues(alpha: 0.34 * pulse),
        CosmicPalette.primaryPurple.withValues(alpha: 0.18 * pulse),
        CosmicPalette.electricBlue.withValues(alpha: 0.08 * pulse),
        Colors.transparent,
      ],
      stops: const [0.0, 0.38, 0.7, 1.0],
    ).createShader(glowRect);
    canvas.drawCircle(center, unit * 0.52, _glowPaint);

    // Tilted orbit ring geometry
    final orbitRect = Rect.fromCenter(
      center: Offset.zero,
      width: unit * 0.94,
      height: unit * 0.34,
    );
    final orbitTilt = -0.34;
    final orbitAngle = reduceMotion ? 0.45 : orbitProgress * 2 * math.pi;

    // Back half of orbit ring (behind the V)
    canvas.save();
    canvas.translate(center.dx, center.dy + unit * 0.02);
    canvas.rotate(orbitTilt);
    _orbitBackPaint
      ..color = CosmicPalette.electricViolet.withValues(alpha: 0.38 * pulse)
      ..strokeWidth = unit * 0.022;
    canvas.drawArc(orbitRect, math.pi, math.pi, false, _orbitBackPaint);
    canvas.restore();

    // Dimensional V-shaped emblem path
    final vPath = Path()
      ..moveTo(center.dx - unit * 0.28, center.dy - unit * 0.24)
      ..lineTo(center.dx - unit * 0.12, center.dy - unit * 0.24)
      ..lineTo(center.dx, center.dy + unit * 0.11)
      ..lineTo(center.dx + unit * 0.12, center.dy - unit * 0.24)
      ..lineTo(center.dx + unit * 0.28, center.dy - unit * 0.24)
      ..lineTo(center.dx + unit * 0.055, center.dy + unit * 0.28)
      ..lineTo(center.dx - unit * 0.055, center.dy + unit * 0.28)
      ..close();

    final vBounds = vPath.getBounds();
    _vFillPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        CosmicPalette.neonPurple,
        CosmicPalette.electricViolet,
        CosmicPalette.primaryPurple,
        CosmicPalette.electricBlue,
      ],
      stops: [0.0, 0.36, 0.7, 1.0],
    ).createShader(vBounds);
    canvas.drawPath(vPath, _vFillPaint);

    // Crisp specular edge highlight on the V emblem
    _vStrokePaint
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xCCF8F6FF), Color(0x66B66BFF), Color(0x8836CFFF)],
      ).createShader(vBounds)
      ..strokeWidth = unit * 0.012;
    canvas.drawPath(vPath, _vStrokePaint);

    // Front half of orbit ring (crossing in front of the V) + orbiting star node
    canvas.save();
    canvas.translate(center.dx, center.dy + unit * 0.02);
    canvas.rotate(orbitTilt);
    _orbitFrontPaint
      ..shader = LinearGradient(
        colors: [
          CosmicPalette.electricViolet.withValues(alpha: 0.75 * pulse),
          CosmicPalette.cyanGlow.withValues(alpha: 0.95 * pulse),
          CosmicPalette.neonPurple.withValues(alpha: 0.8 * pulse),
        ],
      ).createShader(orbitRect)
      ..strokeWidth = unit * 0.024;
    canvas.drawArc(orbitRect, 0, math.pi, false, _orbitFrontPaint);

    // Orbiting luminous star node along the ring
    final nodeX = (orbitRect.width * 0.5) * math.cos(orbitAngle);
    final nodeY = (orbitRect.height * 0.5) * math.sin(orbitAngle);
    final nodeCenter = Offset(nodeX, nodeY);
    _starPaint.color = CosmicPalette.cyanGlow.withValues(alpha: 0.35 * pulse);
    canvas.drawCircle(nodeCenter, unit * 0.048, _starPaint);
    _starPaint.color = CosmicPalette.whiteText;
    canvas.drawCircle(nodeCenter, unit * 0.018, _starPaint);
    canvas.restore();

    // Signature 4-point luminous star accent near upper-right tip of V
    _drawFourPointStar(
      canvas,
      Offset(center.dx + unit * 0.25, center.dy - unit * 0.27),
      unit * 0.055 * pulse,
    );
  }

  void _drawFourPointStar(Canvas canvas, Offset center, double r) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    _starPaint.color = CosmicPalette.whiteText.withValues(alpha: 0.95);
    canvas.drawPath(path, _starPaint);
  }

  @override
  bool shouldRepaint(covariant OrbitLogoPainter oldDelegate) {
    return oldDelegate.orbitProgress != orbitProgress ||
        oldDelegate.glowProgress != glowProgress ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';

/// Compact, feature-specific illustrations for Discover's relationship tools.
/// These replace unrelated profile photos in the SoulMatch section.
class DiscoverFeatureArtwork extends StatelessWidget {
  const DiscoverFeatureArtwork({
    required this.featureTitle,
    required this.isDark,
    super.key,
  });

  final String featureTitle;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final assetPath = switch (featureTitle) {
      'SoulMatch Engine' => AssetConstants.soulmatchEngine,
      'Synastry Heatmap' => AssetConstants.synastryHeatmap,
      'Chemistry Quiz' => AssetConstants.chemistryQuiz,
      'Personality Insights' => AssetConstants.personalityInsights,
      'Love Languages' => AssetConstants.loveLanguages,
      _ => null,
    };

    final fallback = CustomPaint(
      painter: _DiscoverFeatureArtworkPainter(
        featureTitle: featureTitle,
        isDark: isDark,
      ),
      child: const SizedBox.expand(),
    );

    return Semantics(
      label: '$featureTitle illustration',
      image: true,
      child: assetPath != null
          ? Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  cacheWidth: 540,
                  errorBuilder: (_, _, _) => fallback,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x14000000), Color(0x28000000)],
                    ),
                  ),
                ),
              ],
            )
          : fallback,
    );
  }
}

class _DiscoverFeatureArtworkPainter extends CustomPainter {
  const _DiscoverFeatureArtworkPainter({
    required this.featureTitle,
    required this.isDark,
  });

  final String featureTitle;
  final bool isDark;

  static const _rose = Color(0xFFC20A45);
  static const _pink = Color(0xFFF5799A);
  static const _violet = Color(0xFF7861C9);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 174, size.height / 82);
    _paintBackground(canvas);

    switch (featureTitle) {
      case 'SoulMatch Engine':
        _paintSoulMatch(canvas);
        break;
      case 'Synastry Heatmap':
        _paintHeatmap(canvas);
        break;
      case 'Chemistry Quiz':
        _paintQuiz(canvas);
        break;
      case 'Personality Insights':
        _paintPersonality(canvas);
        break;
      case 'Love Languages':
        _paintLoveLanguages(canvas);
        break;
      default:
        _paintSoulMatch(canvas);
        break;
    }

    canvas.restore();
  }

  void _paintBackground(Canvas canvas) {
    final rect = const Rect.fromLTWH(0, 0, 174, 82);
    final colors = isDark
        ? const [Color(0xFF251A2D), Color(0xFF3C2032)]
        : const [Color(0xFFFFF3F6), Color(0xFFF9E1EB)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(rect),
    );
  }

  void _paintSoulMatch(Canvas canvas) {
    final center = const Offset(111, 41);
    final orbitPaint = Paint()
      ..color = _violet.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawOval(
      Rect.fromCenter(center: center, width: 101, height: 47),
      orbitPaint,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.48);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 93, height: 39),
      orbitPaint..color = _rose.withValues(alpha: 0.48),
    );
    canvas.restore();

    _drawStar(canvas, const Offset(59, 23), 4, _violet);
    _drawStar(canvas, const Offset(150, 60), 3, _rose);
    _drawStar(canvas, const Offset(145, 19), 2.5, _pink);
    _drawHeart(canvas, center, 18, _rose);
    _drawDot(canvas, const Offset(71, 41), 3.5, _violet);
    _drawDot(canvas, const Offset(151, 41), 3.5, _pink);
  }

  void _paintHeatmap(Canvas canvas) {
    const rows = [
      [0.94, 0.85, 0.73, 0.61, 0.45],
      [0.82, 0.92, 0.79, 0.66, 0.50],
      [0.70, 0.84, 0.96, 0.79, 0.60],
      [0.56, 0.67, 0.82, 0.93, 0.74],
    ];
    const startX = 62.0;
    const startY = 11.0;
    const cellWidth = 16.0;
    const cellHeight = 14.0;
    final paint = Paint();

    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        final value = rows[row][column];
        final color = Color.lerp(_violet, _pink, value)!;
        final rect = Rect.fromLTWH(
          startX + column * (cellWidth + 2),
          startY + row * (cellHeight + 2),
          cellWidth,
          cellHeight,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(3)),
          paint..color = color.withValues(alpha: isDark ? 0.85 : 0.78),
        );
      }
    }

    final linkCenter = const Offset(151, 41);
    canvas.drawCircle(
      linkCenter,
      18,
      Paint()..color = Colors.white.withValues(alpha: isDark ? 0.1 : 0.7),
    );
    _drawLink(canvas, linkCenter, _rose);
    _drawStar(canvas, const Offset(42, 19), 3, _violet);
    _drawDot(canvas, const Offset(37, 59), 3, _pink);
  }

  void _paintQuiz(Canvas canvas) {
    final cardRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(57, 8, 104, 66),
      const Radius.circular(11),
    );
    canvas.drawRRect(
      cardRect,
      Paint()
        ..color = (isDark ? const Color(0xFF493342) : Colors.white).withValues(
          alpha: 0.96,
        ),
    );

    final progressBack = Paint()
      ..color = _rose.withValues(alpha: isDark ? 0.28 : 0.14)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(68, 20), const Offset(150, 20), progressBack);
    canvas.drawLine(
      const Offset(68, 20),
      const Offset(111, 20),
      Paint()
        ..color = _rose
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    _drawLines(canvas, const Offset(68, 31), [60, 43], _mutedLineColor);
    _drawChoice(canvas, const Rect.fromLTWH(66, 45, 87, 10), true);
    _drawChoice(canvas, const Rect.fromLTWH(66, 60, 76, 7), false);

    canvas.drawCircle(
      const Offset(30, 41),
      17,
      Paint()..color = _rose.withValues(alpha: isDark ? 0.22 : 0.12),
    );
    _drawQuestionMark(canvas, const Offset(30, 41), _rose);
    _drawStar(canvas, const Offset(25, 14), 2.5, _violet);
    _drawDot(canvas, const Offset(40, 65), 3, _pink);
  }

  Color get _mutedLineColor => isDark
      ? const Color(0xFFCCAEBB).withValues(alpha: 0.48)
      : const Color(0xFF9A7C88).withValues(alpha: 0.3);

  void _paintPersonality(Canvas canvas) {
    final barBack = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.16)
          : _rose.withValues(alpha: 0.12)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const barStarts = [14.0, 14.0, 14.0];
    const barYs = [25.0, 41.0, 57.0];
    const barLengths = [32.0, 25.0, 36.0];
    for (var i = 0; i < barYs.length; i++) {
      canvas.drawLine(
        Offset(barStarts[i], barYs[i]),
        Offset(barStarts[i] + 39, barYs[i]),
        barBack,
      );
      canvas.drawLine(
        Offset(barStarts[i], barYs[i]),
        Offset(barStarts[i] + barLengths[i], barYs[i]),
        Paint()
          ..color = i == 1 ? _violet : _rose
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }

    const center = Offset(124, 41);
    const outerRadius = 30.0;
    for (var ring = 1; ring <= 3; ring++) {
      _drawPolygon(
        canvas,
        center,
        outerRadius * ring / 3,
        5,
        Paint()
          ..color = _violet.withValues(alpha: isDark ? 0.35 : 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    final values = [0.83, 0.61, 0.92, 0.68, 0.77];
    final points = _polygonPoints(center, outerRadius, 5, values: values);
    final path = Path()..addPolygon(points, true);
    canvas.drawPath(
      path,
      Paint()
        ..color = _pink.withValues(alpha: isDark ? 0.36 : 0.32)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = _rose
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    for (final point in points) {
      _drawDot(canvas, point, 2.1, _rose);
    }
  }

  void _paintLoveLanguages(Canvas canvas) {
    const centers = [
      Offset(20, 41),
      Offset(53.5, 41),
      Offset(87, 41),
      Offset(120.5, 41),
      Offset(154, 41),
    ];
    const icons = [
      Icons.chat_bubble_rounded,
      Icons.volunteer_activism_rounded,
      Icons.card_giftcard_rounded,
      Icons.access_time_rounded,
      Icons.touch_app_rounded,
    ];
    final connector = Paint()
      ..color = _pink.withValues(alpha: 0.62)
      ..strokeWidth = 2;
    for (var index = 0; index < centers.length - 1; index++) {
      canvas.drawLine(centers[index], centers[index + 1], connector);
    }
    for (var index = 0; index < centers.length; index++) {
      canvas.drawCircle(
        centers[index],
        12,
        Paint()
          ..color = (index.isEven ? _rose : _violet).withValues(
            alpha: isDark ? 0.3 : 0.16,
          ),
      );
      _drawMaterialIcon(
        canvas,
        icons[index],
        centers[index],
        index.isEven ? _rose : _violet,
        13,
      );
    }
    _drawStar(canvas, const Offset(158, 20), 3, _violet);
  }

  void _drawLines(
    Canvas canvas,
    Offset start,
    List<double> widths,
    Color color,
  ) {
    for (var index = 0; index < widths.length; index++) {
      canvas.drawLine(
        start + Offset(0, index * 5.0),
        start + Offset(widths[index], index * 5.0),
        Paint()
          ..color = color
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _drawChoice(Canvas canvas, Rect rect, bool selected) {
    final fill = selected
        ? _pink.withValues(alpha: isDark ? 0.42 : 0.2)
        : _mutedLineColor.withValues(alpha: 0.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(5)),
      Paint()..color = fill,
    );
    canvas.drawCircle(
      Offset(rect.left + 7, rect.center.dy),
      2.4,
      Paint()..color = selected ? _rose : _mutedLineColor,
    );
    canvas.drawLine(
      Offset(rect.left + 14, rect.center.dy),
      Offset(rect.right - 8, rect.center.dy),
      Paint()
        ..color = selected ? _rose.withValues(alpha: 0.52) : _mutedLineColor
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawQuestionMark(Canvas canvas, Offset center, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: '?',
        style: TextStyle(
          color: color,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  void _drawMaterialIcon(
    Canvas canvas,
    IconData icon,
    Offset center,
    Color color,
    double size,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          color: color,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  void _drawLink(Canvas canvas, Offset center, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -4, 14, 8),
        const Radius.circular(4),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-2, -4, 14, 8),
        const Radius.circular(4),
      ),
      paint,
    );
    canvas.restore();
  }

  void _drawHeart(Canvas canvas, Offset center, double size, Color color) {
    final half = size / 2;
    final path = Path()
      ..moveTo(center.dx, center.dy + half * 0.76)
      ..cubicTo(
        center.dx - half * 0.2,
        center.dy + half * 0.55,
        center.dx - size,
        center.dy - half * 0.08,
        center.dx - half * 0.7,
        center.dy - half * 0.63,
      )
      ..cubicTo(
        center.dx - half * 0.35,
        center.dy - size,
        center.dx,
        center.dy - half * 0.55,
        center.dx,
        center.dy - half * 0.22,
      )
      ..cubicTo(
        center.dx,
        center.dy - half * 0.55,
        center.dx + half * 0.35,
        center.dy - size,
        center.dx + half * 0.7,
        center.dy - half * 0.63,
      )
      ..cubicTo(
        center.dx + size,
        center.dy - half * 0.08,
        center.dx + half * 0.2,
        center.dy + half * 0.55,
        center.dx,
        center.dy + half * 0.76,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path();
    for (var point = 0; point < 8; point++) {
      final angle = -math.pi / 2 + point * math.pi / 4;
      final pointRadius = point.isEven ? radius : radius * 0.35;
      final offset = Offset(
        center.dx + pointRadius * math.cos(angle),
        center.dy + pointRadius * math.sin(angle),
      );
      if (point == 0) {
        path.moveTo(offset.dx, offset.dy);
      } else {
        path.lineTo(offset.dx, offset.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawDot(Canvas canvas, Offset center, double radius, Color color) {
    canvas.drawCircle(center, radius, Paint()..color = color);
  }

  void _drawPolygon(
    Canvas canvas,
    Offset center,
    double radius,
    int sides,
    Paint paint,
  ) {
    canvas.drawPath(
      Path()..addPolygon(_polygonPoints(center, radius, sides), true),
      paint,
    );
  }

  List<Offset> _polygonPoints(
    Offset center,
    double radius,
    int sides, {
    List<double>? values,
  }) {
    return List.generate(sides, (index) {
      final angle = -math.pi / 2 + index * 2 * math.pi / sides;
      final pointRadius = radius * (values?[index] ?? 1);
      return Offset(
        center.dx + pointRadius * math.cos(angle),
        center.dy + pointRadius * math.sin(angle),
      );
    });
  }

  @override
  bool shouldRepaint(covariant _DiscoverFeatureArtworkPainter oldDelegate) {
    return featureTitle != oldDelegate.featureTitle ||
        isDark != oldDelegate.isDark;
  }
}

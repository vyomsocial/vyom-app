import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

/// Circular Compatibility Score Ring Widget
/// Displays a percentage with a smooth circular gradient arc.
class CompatibilityScoreRing extends StatelessWidget {
  final double score; // 0 to 100
  final double size;
  final double strokeWidth;
  final String? label;
  final bool showPercentage;
  final Color? textColor;
  final Color? trackColor;

  const CompatibilityScoreRing({
    super.key,
    required this.score,
    this.size = 80,
    this.strokeWidth = 6,
    this.label,
    this.showPercentage = true,
    this.textColor,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final clampedScore = score.clamp(0.0, 100.0);
    final tokens = context.vyomColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(size, size),
                painter: _ScoreRingPainter(
                  score: clampedScore,
                  strokeWidth: strokeWidth,
                  trackColor: trackColor ?? tokens.primarySoft,
                  startColor: tokens.primary,
                  endColor: tokens.secondaryAccent,
                ),
              ),
              if (showPercentage)
                Text(
                  '${clampedScore.toInt()}%',
                  style:
                      AppTextStyles.titleSm(
                        color: textColor ?? tokens.textPrimary,
                      ).copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: size * 0.28,
                      ),
                ),
            ],
          ),
        ),
        if (label != null) ...[
          const SizedBox(height: 6),
          Text(label!, style: AppTextStyles.labelCaps(color: tokens.primary)),
        ],
      ],
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  final double score;
  final double strokeWidth;
  final Color trackColor;
  final Color startColor;
  final Color endColor;

  _ScoreRingPainter({
    required this.score,
    required this.strokeWidth,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Background Track Paint
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    // Active Progress Arc Paint
    final rect = Rect.fromCircle(center: center, radius: radius);
    final gradient = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: [startColor, endColor, startColor],
    );

    final progressPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = (score / 100) * 2 * math.pi;
    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter oldDelegate) {
    return oldDelegate.score != score || oldDelegate.strokeWidth != strokeWidth;
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';

/// 5-Axis Visual Chemistry Radar Chart
/// Custom-painted polygon visualization for VYOM Intelligence
class ChemistryRadarChart extends StatelessWidget {
  final Map<String, double> attributes; // Axis name -> value (0.0 to 1.0)
  final double size;

  const ChemistryRadarChart({
    super.key,
    required this.attributes,
    this.size = 240,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: _RadarPainter(
          attributes: attributes,
          isDark: ThemeController.isDark(context),
        ),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final Map<String, double> attributes;
  final bool isDark;

  _RadarPainter({required this.attributes, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.38;
    final keys = attributes.keys.toList();
    final count = keys.length;
    if (count < 3) return;

    final angleStep = (2 * math.pi) / count;

    // Grid webs (3 concentric polygon levels)
    final webPaint = Paint()
      ..color = (isDark ? Colors.white : AppColors.outlineVariant).withValues(
        alpha: isDark ? 0.22 : 0.8,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int level = 1; level <= 3; level++) {
      final levelRadius = (radius / 3) * level;
      final path = Path();
      for (int i = 0; i < count; i++) {
        final angle = -math.pi / 2 + (i * angleStep);
        final x = center.dx + levelRadius * math.cos(angle);
        final y = center.dy + levelRadius * math.sin(angle);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();
      canvas.drawPath(path, webPaint);
    }

    // Spokes from center
    for (int i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (i * angleStep);
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      canvas.drawLine(center, Offset(x, y), webPaint);
    }

    // Data polygon
    final polyPath = Path();
    final points = <Offset>[];

    for (int i = 0; i < count; i++) {
      final val = (attributes[keys[i]] ?? 0.5).clamp(0.0, 1.0);
      final angle = -math.pi / 2 + (i * angleStep);
      final x = center.dx + (radius * val) * math.cos(angle);
      final y = center.dy + (radius * val) * math.sin(angle);
      final pt = Offset(x, y);
      points.add(pt);

      if (i == 0) {
        polyPath.moveTo(x, y);
      } else {
        polyPath.lineTo(x, y);
      }
    }
    polyPath.close();

    // Fill polygon
    final fillPaint = Paint()
      ..color = (isDark ? const Color(0xFF54B8FF) : AppColors.primary)
          .withValues(alpha: isDark ? 0.3 : 0.28)
      ..style = PaintingStyle.fill;
    canvas.drawPath(polyPath, fillPaint);

    // Border line
    final borderPaint = Paint()
      ..color = isDark ? const Color(0xFF82D4FF) : AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(polyPath, borderPaint);

    // Draw vertex dots
    final dotPaint = Paint()
      ..color = isDark ? const Color(0xFF82D4FF) : AppColors.primary
      ..style = PaintingStyle.fill;
    final dotOuterPaint = Paint()
      ..color = isDark ? const Color(0xFF102747) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final pt in points) {
      canvas.drawCircle(pt, 4.0, dotPaint);
      canvas.drawCircle(pt, 4.0, dotOuterPaint);
    }

    // Draw text labels around perimeter
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    for (int i = 0; i < count; i++) {
      final label = keys[i];
      final valPercent = ((attributes[label] ?? 0.0) * 100).toInt();
      final angle = -math.pi / 2 + (i * angleStep);
      final labelRadius = radius + 22;
      final x = center.dx + labelRadius * math.cos(angle);
      final y = center.dy + labelRadius * math.sin(angle);

      textPainter.text = TextSpan(
        text: '$label\n$valPercent%',
        style: AppTextStyles.labelCaps(
          color: isDark ? const Color(0xFFE0F2FF) : AppColors.onSurface,
        ).copyWith(fontSize: 11, fontWeight: FontWeight.w700, height: 1.1),
      );
      textPainter.layout();
      final maxLeft = math.max(2.0, size.width - textPainter.width - 2);
      final maxTop = math.max(2.0, size.height - textPainter.height - 2);
      final labelLeft = (x - textPainter.width / 2)
          .clamp(2.0, maxLeft)
          .toDouble();
      final labelTop = (y - textPainter.height / 2)
          .clamp(2.0, maxTop)
          .toDouble();
      textPainter.paint(canvas, Offset(labelLeft, labelTop));
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.attributes != attributes || oldDelegate.isDark != isDark;
}

import 'package:flutter/material.dart';

/// Shared dark telemetry surface for SoulMatch and chemistry visualizations.
class SoulMatchTechPanel extends StatelessWidget {
  const SoulMatchTechPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF081729), Color(0xFF102747), Color(0xFF0A1B31)],
        ),
        border: Border.all(
          color: const Color(0xFF75B9FF).withValues(alpha: .3),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF326DBB).withValues(alpha: .15),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _TelemetryGridPainter()),
            ),
          ),
          Positioned(
            top: -58,
            right: -34,
            child: IgnorePointer(
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF4AB8FF).withValues(alpha: .18),
                      const Color(0xFF4AB8FF).withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

class _TelemetryGridPainter extends CustomPainter {
  const _TelemetryGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFF9BD2FF).withValues(alpha: .055)
      ..strokeWidth = 1;
    const spacing = 24.0;
    for (var x = 0.0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final orbit = Paint()
      ..color = const Color(0xFF72C4FF).withValues(alpha: .12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final center = Offset(size.width + 4, -8);
    for (final radius in [50.0, 76.0, 102.0]) {
      canvas.drawCircle(center, radius, orbit);
    }

    final node = Paint()
      ..color = const Color(0xFF8DD9FF).withValues(alpha: .48);
    canvas.drawCircle(Offset(size.width - 44, 33), 2.2, node);
    canvas.drawCircle(Offset(size.width - 80, 66), 1.5, node);
    canvas.drawCircle(Offset(size.width - 27, 91), 1.5, node);
  }

  @override
  bool shouldRepaint(covariant _TelemetryGridPainter oldDelegate) => false;
}

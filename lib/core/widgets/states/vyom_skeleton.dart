import 'package:flutter/material.dart';

import '../../theme/theme_controller.dart';

/// Smooth pulsing skeleton box that automatically adapts to Light & Dark mode.
class VyomSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const VyomSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  State<VyomSkeletonBox> createState() => _VyomSkeletonBoxState();
}

class _VyomSkeletonBoxState extends State<VyomSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = ThemeController.tokens(context);
    final baseColor = tokens.surfaceSecondary;
    final highlightColor = tokens.isDark
        ? tokens.surfaceElevated
        : tokens.borderSubtle;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(baseColor, highlightColor, _controller.value),
            borderRadius: widget.borderRadius,
          ),
        );
      },
    );
  }
}

/// Full-width loading placeholder for the profile screen.
class VyomProfileSkeleton extends StatelessWidget {
  const VyomProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: const [
        VyomSkeletonBox(height: 130, borderRadius: BorderRadius.zero),
        Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  VyomSkeletonBox(
                    width: 72,
                    height: 72,
                    borderRadius: BorderRadius.all(Radius.circular(999)),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        VyomSkeletonBox(width: 160, height: 18),
                        SizedBox(height: 8),
                        VyomSkeletonBox(width: 120, height: 14),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        VyomSkeletonBox(width: 36, height: 18),
                        SizedBox(height: 6),
                        VyomSkeletonBox(width: 64, height: 12),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        VyomSkeletonBox(width: 36, height: 18),
                        SizedBox(height: 6),
                        VyomSkeletonBox(width: 64, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VyomSkeletonBox(width: 130, height: 18),
                    SizedBox(height: 12),
                    VyomSkeletonBox(width: double.infinity, height: 12),
                    SizedBox(height: 8),
                    VyomSkeletonBox(width: 220, height: 12),
                    SizedBox(height: 22),
                    VyomSkeletonBox(width: 170, height: 18),
                    SizedBox(height: 12),
                    VyomSkeletonBox(width: double.infinity, height: 12),
                    SizedBox(height: 8),
                    VyomSkeletonBox(width: 190, height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

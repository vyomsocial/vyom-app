import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/theme_controller.dart';

/// Standard VYOM Card Container
class VyomCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Border? border;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? boxShadow;

  const VyomCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppDimensions.gutter),
    this.margin,
    this.onTap,
    this.color,
    this.border,
    this.borderRadius,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBorderRadius = borderRadius ?? AppDimensions.roundedDefault;
    final isDark = ThemeController.isDark(context);

    Widget content = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? ThemeController.cardColor(context),
        borderRadius: effectiveBorderRadius,
        border:
            border ??
            Border.all(
              color: isDark
                  ? ThemeController.borderColor(context).withValues(alpha: 0.9)
                  : ThemeController.borderColor(context),
              width: 0.9,
            ),
        boxShadow:
            boxShadow ??
            (isDark
                ? const [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ]
                : AppDimensions.softShadow),
      ),
      child: child,
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: effectiveBorderRadius,
          splashColor: AppColors.primary.withValues(alpha: 0.08),
          highlightColor: AppColors.primary.withValues(alpha: 0.04),
          child: content,
        ),
      );
    }

    return content;
  }
}

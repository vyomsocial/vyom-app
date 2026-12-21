import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';

/// Pill-shaped primary action button backed by centralized [VyomColorTokens].
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isSecondary;
  final bool isLoading;
  final double? width;

  const PrimaryButton({
    super.key,
    String? label,
    String? text,
    required this.onPressed,
    this.icon,
    this.isSecondary = false,
    this.isLoading = false,
    this.width,
  }) : label = label ?? text ?? '';

  @override
  Widget build(BuildContext context) {
    final effectiveWidth = width ?? double.infinity;
    final tokens = context.vyomColors;
    final bool isDisabled = onPressed == null || isLoading;

    if (isSecondary) {
      final bgCol = tokens.surfaceSecondary;
      final fgCol = isDisabled ? tokens.textTertiary : tokens.textPrimary;
      final borderCol = tokens.border;

      return SizedBox(
        width: effectiveWidth,
        height: 52,
        child: OutlinedButton(
          onPressed: isDisabled ? null : onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: bgCol,
            foregroundColor: fgCol,
            side: BorderSide(color: borderCol, width: 1.2),
            shape: const RoundedRectangleBorder(
              borderRadius: AppDimensions.roundedFull,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading) ...[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fgCol,
                  ),
                ),
                const SizedBox(width: 8),
              ] else if (icon != null) ...[
                Icon(icon, size: 18, color: fgCol),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelInteractive(color: fgCol),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final bgCol = isDisabled ? tokens.surfaceSecondary : tokens.primary;
    final fgCol = isDisabled ? tokens.textTertiary : tokens.textOnPrimary;

    return Container(
      width: effectiveWidth,
      height: 52,
      decoration: BoxDecoration(
        borderRadius: AppDimensions.roundedFull,
        color: bgCol,
        boxShadow: isDisabled || tokens.isDark
            ? null
            : AppDimensions.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppDimensions.roundedFull,
          hoverColor: tokens.primaryHover.withValues(alpha: 0.12),
          splashColor: tokens.primaryPressed.withValues(alpha: 0.16),
          onTap: isDisabled ? null : onPressed,
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading) ...[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgCol,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (icon != null) ...[
                  Icon(icon, size: 20, color: fgCol),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelInteractive(color: fgCol),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

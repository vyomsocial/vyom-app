import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';

/// Pill tag chip for interests, qualities, and categories.
class InteractiveChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final IconData? icon;

  const InteractiveChip({
    super.key,
    required this.label,
    this.isSelected = false,
    this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    final unselectedBg = tokens.surface;
    final unselectedBorder = tokens.border;
    final unselectedText = tokens.textPrimary;
    final unselectedIcon = tokens.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.roundedFull,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: AppDimensions.roundedFull,
          color: isSelected ? tokens.primary : unselectedBg,
          border: Border.all(
            color: isSelected ? tokens.primary : unselectedBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: isSelected ? tokens.textOnPrimary : unselectedIcon,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style:
                  AppTextStyles.bodySm(
                    color: isSelected ? tokens.textOnPrimary : unselectedText,
                  ).copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

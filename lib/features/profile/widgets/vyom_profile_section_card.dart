import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/profile_completion.dart';
import '../../../models/complete_user_profile_model.dart';

/// Live profile completion banner backed by [ProfileCompletionEngine].
/// Displays exact percentage, #326DBB progress bar, completed/missing summary,
/// and an optional action button to jump to the next incomplete section.
class VyomProfileCompletionBanner extends StatelessWidget {
  final CompleteUserProfile profile;
  final VoidCallback? onContinuePressed;
  final String continueLabel;
  final bool fullWidth;

  const VyomProfileCompletionBanner({
    super.key,
    required this.profile,
    this.onContinuePressed,
    this.continueLabel = 'Complete Next Step',
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    final score = ProfileCompletionEngine.calculate(profile);
    final pct = (score * 100).round().clamp(0, 100);
    final remaining = ProfileCompletionEngine.remainingSections(profile);
    final recommendations = ProfileCompletionEngine.getRecommendations(profile);
    final isDark = ThemeController.isDark(context);
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final accent = ThemeController.accentColor(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.14)
            : AppColors.primary.withValues(alpha: 0.06),
        borderRadius: fullWidth
            ? BorderRadius.zero
            : BorderRadius.circular(AppDimensions.radiusLg),
        border: fullWidth
            ? Border(
                bottom: BorderSide(
                  color: AppColors.primary.withValues(
                    alpha: isDark ? 0.35 : 0.2,
                  ),
                ),
              )
            : Border.all(
                color: AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.2),
              ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile Completion',
                      style: AppTextStyles.labelMd(color: textCol)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      ProfileCompletionEngine.milestoneMessage(score),
                      style: AppTextStyles.bodySm(color: subCol),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: AppDimensions.roundedFull,
                ),
                child: Text(
                  '$pct%',
                  style: AppTextStyles.labelSm(color: Colors.white)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: AppDimensions.roundedFull,
            child: LinearProgressIndicator(
              value: score.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: ThemeController.borderColor(context),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          if (remaining.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Still to add: ${remaining.take(3).join(' • ')}',
              style: AppTextStyles.bodySm(color: subCol),
            ),
          ],
          if (recommendations.isNotEmpty && onContinuePressed != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Next: ${recommendations.first.title}',
                    style: AppTextStyles.labelSm(color: accent),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: onContinuePressed,
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    continueLabel,
                    style: AppTextStyles.labelSm(color: accent)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Reusable themed section card for profile detail & editing screens.
class VyomProfileSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Widget? trailing;

  const VyomProfileSectionCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.titleSm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: AppTextStyles.bodySm(color: subCol),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Consistent #326DBB selectable pill chip for interests, values, and preferences.
class VyomSelectableChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const VyomSelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final borderCol = ThemeController.borderColor(context);
    final cardCol = ThemeController.cardColor(context);

    return InkWell(
      onTap: onTap,
      borderRadius: AppDimensions.roundedFull,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : cardCol,
          borderRadius: AppDimensions.roundedFull,
          border: Border.all(color: selected ? AppColors.primary : borderCol),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: selected ? Colors.white : AppColors.primary,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style:
                  AppTextStyles.labelSm(
                    color: selected ? Colors.white : textCol,
                  ).copyWith(
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

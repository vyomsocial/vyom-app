import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_dimensions.dart';
import '../../theme/app_text_styles.dart';

/// Trait / Compatibility Progress Bar
class TraitProgressBar extends StatelessWidget {
  final String label;
  final double score; // 0.0 to 1.0 or 0 to 100
  final String? description;
  final String? lowTag;
  final String? highTag;

  const TraitProgressBar({
    super.key,
    required this.label,
    required this.score,
    this.description,
    this.lowTag,
    this.highTag,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.vyomColors;
    final normalized = score > 1.0
        ? (score / 100).clamp(0.0, 1.0)
        : score.clamp(0.0, 1.0);
    final percentInt = (normalized * 100).toInt();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: AppTextStyles.bodySm(color: tokens.textPrimary)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                '$percentInt%',
                style: AppTextStyles.labelInteractive(color: tokens.primary)
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppDimensions.roundedFull,
            child: Container(
              height: 8,
              width: double.infinity,
              color: tokens.primarySoft,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: normalized,
                child: Container(
                  decoration: BoxDecoration(
                    color: tokens.primary,
                    borderRadius: AppDimensions.roundedFull,
                  ),
                ),
              ),
            ),
          ),
          if (lowTag != null || highTag != null) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  lowTag ?? '',
                  style: AppTextStyles.labelSm(color: tokens.textSecondary),
                ),
                Text(
                  highTag ?? '',
                  style: AppTextStyles.labelSm(color: tokens.textSecondary),
                ),
              ],
            ),
          ],
          if (description != null) ...[
            const SizedBox(height: 4),
            Text(
              description!,
              style: AppTextStyles.bodySm(color: tokens.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

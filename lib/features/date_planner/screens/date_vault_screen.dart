import 'package:flutter/material.dart';

import '../../../core/widgets/images/vyom_network_image.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';

/// Date Memory Vault & Post-Date Debrief Screen
/// Direct reproduction of Google Stitch date_memory_vault_light_mode_vyom & post_date_debrief_feedback_light_mode_vyom.
class DateVaultScreen extends StatelessWidget {
  const DateVaultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Date Memory Vault',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Encrypted Date Reflections',
              style: AppTextStyles.headlineMd(color: AppColors.onSurface),
            ),
            const SizedBox(height: 4),
            Text(
              'Private feedback and memories saved after your dates to tune your future compatibility recommendations.',
              style: AppTextStyles.bodyMd(color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 20),

            // Post-Date Debrief Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(color: AppColors.outlineVariant, width: 0.8),
                boxShadow: AppDimensions.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          ClipOval(
                            child: VyomNetworkImage(
                              imageUrl: AssetConstants.elenaPortrait,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Date with Elena Vance',
                                style: AppTextStyles.titleSm(
                                  color: AppColors.onSurface,
                                ).copyWith(fontSize: 14),
                              ),
                              Text(
                                'Tate Modern Cafe • Oct 10',
                                style: AppTextStyles.labelSm(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: context.vyomColors.success.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: AppDimensions.roundedFull,
                        ),
                        child: Text(
                          'DEBRIEF COMPLETED',
                          style: AppTextStyles.labelCaps(
                            color: context.vyomColors.success,
                          ).copyWith(fontSize: 8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Chemistry Calibration Outcome',
                    style: AppTextStyles.labelCaps(
                      color: context.vyomColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Shared values: High aesthetic sync, relaxed pace. Elena reported feeling genuine intellectual warmth.',
                    style: AppTextStyles.bodySm(
                      color: context.vyomColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.star,
                        size: 16,
                        color: context.vyomColors.warning,
                      ),
                      Icon(
                        Icons.star,
                        size: 16,
                        color: context.vyomColors.warning,
                      ),
                      Icon(
                        Icons.star,
                        size: 16,
                        color: context.vyomColors.warning,
                      ),
                      Icon(
                        Icons.star,
                        size: 16,
                        color: context.vyomColors.warning,
                      ),
                      Icon(
                        Icons.star_half,
                        size: 16,
                        color: context.vyomColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '4.8 / 5 Chemistry Rating',
                        style: AppTextStyles.labelSm(
                          color: context.vyomColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Pending Debrief Prompt Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.vyomColors.primarySoft,
                borderRadius: AppDimensions.roundedDefault,
                border: Border.all(
                  color: context.vyomColors.border,
                  width: 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.rate_review_outlined,
                        color: context.vyomColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Upcoming Debrief for Maya',
                        style: AppTextStyles.titleSm(color: AppColors.primary)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Following your Saturday booking at The Sound Archive, Vyom will prompt you with a 60-second reflection.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

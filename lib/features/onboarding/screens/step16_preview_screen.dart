import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../../../core/widgets/images/vyom_network_image.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step16PreviewScreen extends StatelessWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;
  final void Function(int stepIndex)? onEditStep;

  const Step16PreviewScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
    this.onEditStep,
  });

  Widget _buildSectionCard({
    required String title,
    required bool isPublic,
    required VoidCallback onEdit,
    required Widget content,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.outlineVariant),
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
                  Text(
                    title,
                    style: AppTextStyles.titleSm(color: AppColors.onSurface),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: isPublic
                          ? AppColors.primaryFixed
                          : AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isPublic ? 'Public' : '🔒 Private',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isPublic
                            ? AppColors.onPrimaryFixedVariant
                            : AppColors.tertiary,
                      ),
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                onPressed: onEdit,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          content,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final canShowDatingPreferences = AdultEligibility.isAdult(d?.dateOfBirth);
    final displayName = d?.displayName ?? 'Maya Lin';
    final age = d?.age ?? 27;
    final city = d?.city ?? 'London';
    final headline =
        d?.headline ?? 'Architectural Designer • Indie Vinyl Lover';
    final bio =
        d?.bio ??
        d?.shortBio ??
        'Curating vintage vinyl & unmapped hiking trails.';

    final primaryPhoto = (d?.photos.isNotEmpty == true)
        ? d!.photos[(d.primaryPhotoIndex).clamp(0, d.photos.length - 1)]
        : AssetConstants.mayaPortrait;

    return OnboardingScaffold(
      stepNumber: 16,
      title: 'Profile Preview',
      subtitle: 'Review your complete identity before submission. Public and private badges are clearly distinguished.',
      nextLabel: 'Confirm & Proceed to Review',
      onNext: onNext,
      onBack: onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero Profile Header
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              gradient: AppColors.roseVelvetGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: VyomNetworkImage.isNetworkReference(primaryPhoto)
                      ? VyomNetworkImage(
                          imageUrl: primaryPhoto,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        )
                      : primaryPhoto.startsWith('assets/')
                      ? Image.asset(
                          primaryPhoto,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        )
                      : (!kIsWeb && File(primaryPhoto).existsSync())
                      ? Image.file(
                          File(primaryPhoto),
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        )
                      : VyomNetworkImage(
                          imageUrl: AssetConstants.mayaPortrait,
                          width: 80,
                          height: 80,
                          fit: BoxFit.cover,
                        ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '$displayName, $age',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.verified_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$city • ${d?.gender ?? "Woman"}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // About Me
          _buildSectionCard(
            title: 'About Me',
            isPublic: true,
            onEdit: () => onEditStep?.call(4),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bio,
                  style: AppTextStyles.bodyMd(color: AppColors.onSurface),
                ),
                if (d?.idealWeekend != null && d!.idealWeekend!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Ideal Weekend:',
                    style: AppTextStyles.titleSm(color: AppColors.primary),
                  ),
                  Text(
                    d.idealWeekend!,
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Basic Information
          _buildSectionCard(
            title: 'Basic Information',
            isPublic: true,
            onEdit: () => onEditStep?.call(3),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Profession: ${d?.profession ?? "Not specified"}'),
                if (d?.education != null) Text('Education: ${d!.education}'),
                if (d?.languages.isNotEmpty == true)
                  Text('Languages: ${d!.languages.join(", ")}'),
                if (d?.workMode != null) Text('Work Mode: ${d!.workMode}'),
              ],
            ),
          ),

          // Personality
          _buildSectionCard(
            title: 'Personality & Values',
            isPublic: true,
            onEdit: () => onEditStep?.call(5),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Energy Dynamic: ${d?.energyType ?? "Ambivert"}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                if (d?.personalValues.isNotEmpty == true) ...[
                  Wrap(
                    spacing: 6,
                    children: d!.personalValues
                        .map(
                          (v) => Chip(
                            label: Text(
                              v,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),

          // Interests
          _buildSectionCard(
            title: 'Interests & Passions',
            isPublic: true,
            onEdit: () => onEditStep?.call(6),
            content: Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  (d?.interests ??
                          [
                            'Acoustic Jazz',
                            'Contemporary Art',
                            'Mid-Century Design',
                          ])
                      .map(
                        (item) => Chip(
                          backgroundColor: AppColors.surfaceContainerHigh,
                          label: Text(
                            item,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      )
                      .toList(),
            ),
          ),

          if (!canShowDatingPreferences)
            _buildSectionCard(
              title: 'Social Preferences',
              isPublic: false,
              onEdit: () => onEditStep?.call(9),
              content: const Text(
                'Teen Mode includes age-appropriate social discovery only.',
              ),
            )
          else
            _buildSectionCard(
              title: 'Relationship Intention & Filters',
              isPublic: false,
              onEdit: () => onEditStep?.call(8),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Looking for: ${d?.relationshipIntention ?? "Long-term Relationship"}',
                  ),
                  Text(
                    'Age range: ${d?.preferredAgeMin ?? 21} - ${d?.preferredAgeMax ?? 35} yrs',
                  ),
                  Text(
                    'Distance bound: Up to ${d?.preferredDistanceKm ?? 50} km',
                  ),
                ],
              ),
            ),

          // Profile Prompts
          if (d?.prompts.isNotEmpty == true)
            _buildSectionCard(
              title: 'Prompts & Stories',
              isPublic: true,
              onEdit: () => onEditStep?.call(13),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: d!.prompts.entries.map((p) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Prompt #${p.key + 1}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          p.value,
                          style: AppTextStyles.bodyMd(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

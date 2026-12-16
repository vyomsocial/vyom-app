import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/cards/vyom_card.dart';
import '../../../core/widgets/images/vyom_network_image.dart';

/// AI Profile Bio & Photo Optimization Screen
/// Feature Module 3: VYOM AI Personal Dating Assistant
class AiProfileOptimizerScreen extends StatefulWidget {
  const AiProfileOptimizerScreen({super.key});

  @override
  State<AiProfileOptimizerScreen> createState() =>
      _AiProfileOptimizerScreenState();
}

class _AiProfileOptimizerScreenState extends State<AiProfileOptimizerScreen> {
  int _selectedBioIndex = 0;

  final List<String> _bioVariations = [
    'Strategist by weekday, analog jazz archivist by night. Seeking an intentional partner who values slow Sunday mornings and unhurried conversations on design, art, and life.',
    'Designing brand narratives in NY & Milan. Passionate about brutalist architecture, pour-over coffee, and genuine emotional authenticity. Let\'s trade book recommendations.',
    'Believer in comfortable silences, radical honesty, and mid-century aesthetics. Looking for a conscious partnership where both of us can thrive and inspire each other.',
  ];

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
          'Profile Optimization Suite',
          style: AppTextStyles.titleSm(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Score Banner
            VyomCard(
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primaryFixed,
                    ),
                    child: Center(
                      child: Text(
                        '88%',
                        style: AppTextStyles.titleSm(color: AppColors.primary)
                            .copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PROFILE RESONANCE SCORE',
                          style: AppTextStyles.labelCaps(
                            color: AppColors.primary,
                          ),
                        ),
                        Text(
                          'High Magnetism Index',
                          style: AppTextStyles.titleSm(
                            color: AppColors.onSurface,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Applying AI bio polish will boost discovery visibility by +35%.',
                          style: AppTextStyles.labelSm(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Photo Quality Analysis
            Text(
              'CURATED PHOTO AUDIT',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildPhotoAuditCard(
                    imageUrl: AssetConstants.profileJulian,
                    badge: '96% Primary',
                    analysis: 'Optimal warm eye contact, crisp depth of field.',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildPhotoAuditCard(
                    imageUrl: AssetConstants.discoverElena,
                    badge: '89% Lifestyle',
                    analysis: 'Authentic candid energy in natural daylight.',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // AI Generated Bio Polish
            Text(
              'AI BIO REWRITES',
              style: AppTextStyles.labelCaps(color: AppColors.primary),
            ),
            const SizedBox(height: 8),
            ...List.generate(_bioVariations.length, (idx) {
              final isSelected = _selectedBioIndex == idx;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedBioIndex = idx),
                  child: VyomCard(
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                      width: isSelected ? 1.8 : 0.8,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Option ${idx + 1} • ${_getBioLabel(idx)}',
                              style: AppTextStyles.labelCaps(
                                color: AppColors.primary,
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle,
                                size: 18,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _bioVariations[idx],
                          style: AppTextStyles.bodySm(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),

            PrimaryButton(
              text: 'Apply Selected Bio to Profile',
              icon: Icons.check,
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppColors.primary,
                    content: Text('Bio updated on Julian Carter\'s profile.'),
                  ),
                );
                Navigator.pop(context);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  String _getBioLabel(int idx) {
    switch (idx) {
      case 0:
        return 'Cultured & Thoughtful';
      case 1:
        return 'Creative & Direct';
      case 2:
        return 'Philosophical & Warm';
      default:
        return 'Curated';
    }
  }

  Widget _buildPhotoAuditCard({
    required String imageUrl,
    required String badge,
    required String analysis,
  }) {
    return VyomCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: AppDimensions.roundedSm,
                child: VyomNetworkImage(
                  imageUrl: imageUrl,
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                bottom: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: AppDimensions.roundedFull,
                  ),
                  child: Text(
                    badge,
                    style: AppTextStyles.labelCaps(color: Colors.white)
                        .copyWith(fontSize: 9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            analysis,
            style: AppTextStyles.labelSm(color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

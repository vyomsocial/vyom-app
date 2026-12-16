import 'package:flutter/material.dart';

import '../../../core/constants/asset_constants.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../soulmatch/widgets/soulmatch_tech_panel.dart';

/// Personality Assessment Introduction Screen
/// Feature Module 2: Dynamic Personality Assessment
class PersonalityAssessmentIntroScreen extends StatelessWidget {
  const PersonalityAssessmentIntroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: textCol),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'PSYCHOLOGY LAB',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            Text(
              'Personality & Chemistry',
              style: AppTextStyles.titleSm(color: textCol),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.gutter,
          10,
          AppDimensions.gutter,
          28,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero Telemetry Panel with Feature Artwork
            SoulMatchTechPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      height: 124,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            AssetConstants.personalityInsights,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF16183D),
                                    Color(0xFF0A1D36),
                                  ],
                                ),
                              ),
                              child: const Icon(
                                Icons.psychology_rounded,
                                size: 46,
                                color: Color(0xFF9BDBFF),
                              ),
                            ),
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x18000000), Color(0xB8081426)],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 12,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B3A5E)
                                    .withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF83C5FF)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: const Text(
                                '4-PILLAR ARCHETYPE · ~4 MIN',
                                style: TextStyle(
                                  color: Color(0xFFD7ECFF),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Dynamic Personality & Chemistry Matrix',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Uncover your attachment style, emotional resonance, and genuine long-term compatibility markers.',
                    style: TextStyle(
                      color: Color(0xFFD2E1F0),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            Text(
              '4 PILLARS OF COMPATIBILITY',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            const SizedBox(height: 10),

            _buildPillarCard(
              context: context,
              icon: Icons.shield_outlined,
              step: '01',
              title: 'Attachment & Autonomy',
              description: 'How you balance personal independence with intimate closeness.',
              cardCol: cardCol,
              borderCol: borderCol,
              textCol: textCol,
              subCol: subCol,
              accentCol: accentCol,
            ),
            const SizedBox(height: 8),
            _buildPillarCard(
              context: context,
              icon: Icons.forum_outlined,
              step: '02',
              title: 'Conflict & Communication',
              description: 'Your instinctive cadence during disagreements and resolution.',
              cardCol: cardCol,
              borderCol: borderCol,
              textCol: textCol,
              subCol: subCol,
              accentCol: accentCol,
            ),
            const SizedBox(height: 8),
            _buildPillarCard(
              context: context,
              icon: Icons.favorite_border_rounded,
              step: '03',
              title: 'Emotional Love Languages',
              description:
                  'How you naturally express and receive deep affection.',
              cardCol: cardCol,
              borderCol: borderCol,
              textCol: textCol,
              subCol: subCol,
              accentCol: accentCol,
            ),
            const SizedBox(height: 8),
            _buildPillarCard(
              context: context,
              icon: Icons.explore_outlined,
              step: '04',
              title: 'Life Horizon & Values',
              description: 'Your fundamental long-term goals and philosophical convictions.',
              cardCol: cardCol,
              borderCol: borderCol,
              textCol: textCol,
              subCol: subCol,
              accentCol: accentCol,
            ),
            const SizedBox(height: 16),

            // Privacy & Ethics Note
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardCol,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 18, color: accentCol),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your responses are encrypted and used to calibrate your relational archetype—never as a clinical diagnostic tool.',
                      style: AppTextStyles.labelSm(color: subCol),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            PrimaryButton(
              text: 'Begin Assessment (~4 min)',
              icon: Icons.arrow_forward_rounded,
              onPressed: () {
                Navigator.pushNamed(context, RouteNames.personalityQuizFlow);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillarCard({
    required BuildContext context,
    required IconData icon,
    required String step,
    required String title,
    required String description,
    required Color cardCol,
    required Color borderCol,
    required Color textCol,
    required Color subCol,
    required Color accentCol,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accentCol.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: accentCol),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      step,
                      style: AppTextStyles.labelCaps(color: accentCol),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.bodySm(color: textCol)
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(description, style: AppTextStyles.labelSm(color: subCol)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

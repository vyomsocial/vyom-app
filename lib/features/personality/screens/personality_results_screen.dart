import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../../../core/widgets/indicators/trait_progress_bar.dart';
import '../../soulmatch/widgets/soulmatch_tech_panel.dart';

/// Personality Assessment Results & Trait Insights Screen
/// Feature Module 2: Dynamic Personality Assessment
class PersonalityResultsScreen extends StatefulWidget {
  const PersonalityResultsScreen({super.key});

  @override
  State<PersonalityResultsScreen> createState() =>
      _PersonalityResultsScreenState();
}

class _PersonalityResultsScreenState extends State<PersonalityResultsScreen> {
  bool _isSaving = false;

  Future<void> _saveArchetype() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = AuthService.instance.currentUser?.id ?? 'guest';
      await prefs.setString(
        'vyom_personality_archetype_$uid',
        'The Empathetic Strategist',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Archetype badge saved to your profile.')),
      );
      Navigator.pushReplacementNamed(context, RouteNames.mainShell);
    } catch (error) {
      debugPrint('Could not save personality archetype: $error');
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save archetype right now.')),
      );
    }
  }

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
              'RELATIONAL ARCHETYPE',
              style: AppTextStyles.labelCaps(color: accentCol),
            ),
            Text(
              'Personality Insights',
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
            // Archetype Showcase Hero Card
            SoulMatchTechPanel(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B3A5E).withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF83C5FF).withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Text(
                      'PRIMARY ARCHETYPE',
                      style: TextStyle(
                        color: Color(0xFFD7ECFF),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'The Empathetic Strategist',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'You navigate romantic connections with thoughtful intention, blending emotional intelligence with calm, grounded clarity.',
                    style: TextStyle(
                      color: Color(0xFFD2E1F0),
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Attachment Style Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardCol,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentCol.withValues(alpha: 0.14),
                    ),
                    child: Icon(
                      Icons.verified_user_rounded,
                      color: accentCol,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ATTACHMENT STYLE',
                          style: AppTextStyles.labelCaps(color: accentCol),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Secure-Autonomous (91%)',
                          style: AppTextStyles.titleSm(color: textCol)
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Healthy self-differentiation with high comfort in deep emotional closeness.',
                          style: AppTextStyles.labelSm(color: subCol),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Dimension Breakdown
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardCol,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NEURAL TRAIT SPECTRUM',
                    style: AppTextStyles.labelCaps(color: accentCol),
                  ),
                  const SizedBox(height: 10),
                  const TraitProgressBar(
                    label: 'Intellectual Chemistry',
                    score: 0.96,
                    lowTag: 'Practical',
                    highTag: 'Philosophical',
                  ),
                  const TraitProgressBar(
                    label: 'Emotional Vulnerability',
                    score: 0.88,
                    lowTag: 'Guarded',
                    highTag: 'Radically Open',
                  ),
                  const TraitProgressBar(
                    label: 'Collaborative Pacing',
                    score: 0.92,
                    lowTag: 'Independent',
                    highTag: 'Harmonious Co-Creator',
                  ),
                  const TraitProgressBar(
                    label: 'Spontaneous Resonance',
                    score: 0.84,
                    lowTag: 'Structured',
                    highTag: 'Impulsive Explorer',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Ideal Complements Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardCol,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.favorite_rounded, size: 18, color: accentCol),
                      const SizedBox(width: 8),
                      Text(
                        'IDEAL MATCH TYPES',
                        style: AppTextStyles.labelCaps(color: accentCol),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildComplementTile(
                    title: 'The Grounded Visionary',
                    sync: '94% Match',
                    desc: 'Builders and creatives who pair aesthetic structure with serene independence.',
                    textCol: textCol,
                    subCol: subCol,
                    accentCol: accentCol,
                  ),
                  Divider(height: 18, color: borderCol),
                  _buildComplementTile(
                    title: 'The Curious Philosopher',
                    sync: '91% Match',
                    desc: 'Thinkers and storytellers who cherish deep midnight discussions and quiet intimacy.',
                    textCol: textCol,
                    subCol: subCol,
                    accentCol: accentCol,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Actions
            PrimaryButton(
              text: _isSaving ? 'Saving...' : 'Save Archetype to Profile',
              icon: Icons.check_circle_outline_rounded,
              isLoading: _isSaving,
              onPressed: _saveArchetype,
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                Navigator.pushReplacementNamed(
                  context,
                  RouteNames.personalityQuizFlow,
                );
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderCol),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(
                'Retake Assessment',
                style: TextStyle(color: textCol),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComplementTile({
    required String title,
    required String sync,
    required String desc,
    required Color textCol,
    required Color subCol,
    required Color accentCol,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: AppTextStyles.titleSm(color: textCol)
                  .copyWith(fontSize: 15),
            ),
            Text(sync, style: AppTextStyles.labelCaps(color: accentCol)),
          ],
        ),
        const SizedBox(height: 3),
        Text(desc, style: AppTextStyles.labelSm(color: subCol)),
      ],
    );
  }
}

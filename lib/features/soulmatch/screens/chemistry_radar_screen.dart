import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/buttons/primary_button.dart';
import '../services/chemistry_quiz_service.dart';
import '../widgets/chemistry_radar_chart.dart';
import '../widgets/soulmatch_tech_panel.dart';

class ChemistryRadarScreen extends StatefulWidget {
  const ChemistryRadarScreen({super.key});

  @override
  State<ChemistryRadarScreen> createState() => _ChemistryRadarScreenState();
}

class _ChemistryRadarScreenState extends State<ChemistryRadarScreen> {
  static const _descriptions = [
    'How much deep conversation and intellectual curiosity matter to you.',
    'How much emotional openness and feeling understood matter to you.',
    'How much an aligned daily rhythm and lifestyle matter to you.',
    'How much shared creative and cultural interests matter to you.',
    'How much compatible affection and closeness matter to you.',
  ];

  late Future<List<int?>> _answers;

  @override
  void initState() {
    super.initState();
    _answers = _loadAnswers();
  }

  Future<List<int?>> _loadAnswers() =>
      ChemistryQuizService.loadAnswers(AuthService.instance.currentUser?.id);

  Future<void> _openQuiz() async {
    final completed = await Navigator.pushNamed(
      context,
      RouteNames.chemistryQuiz,
    );
    if (completed == true && mounted) {
      setState(() => _answers = _loadAnswers());
    }
  }

  ({String title, String subtitle}) _archetypeFor(List<int?> answers) {
    var topIdx = 0;
    var topVal = -1;
    for (var i = 0; i < answers.length; i++) {
      final v = answers[i] ?? 0;
      if (v > topVal) {
        topVal = v;
        topIdx = i;
      }
    }
    switch (topIdx) {
      case 0:
        return (
          title: 'The Deep Connector',
          subtitle:
              'You thrive on curiosity, late-night talks, and mental spark.',
        );
      case 1:
        return (
          title: 'The Empathic Romantic',
          subtitle:
              'Emotional safety and genuine vulnerability come first for you.',
        );
      case 2:
        return (
          title: 'The Rhythm Seeker',
          subtitle: 'Shared daily habits and effortless flow build lasting chemistry.',
        );
      case 3:
        return (
          title: 'The Creative Muse',
          subtitle: 'Art, music, and shared curiosity keep your bond electric.',
        );
      default:
        return (
          title: 'The Warm Anchor',
          subtitle: 'Affection, presence, and closeness define your ideal connection.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textCol = ThemeController.textColor(context);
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
              'CHEMISTRY / PROFILE SIGNAL',
              style: AppTextStyles.labelCaps(
                color: ThemeController.accentColor(context),
              ),
            ),
            Text('Radar profile', style: AppTextStyles.titleSm(color: textCol)),
          ],
        ),
        centerTitle: true,
      ),
      body: FutureBuilder<List<int?>>(
        future: _answers,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }
          if (snapshot.hasError) {
            return _buildErrorState();
          }
          final answers = snapshot.data ?? const <int?>[];
          if (!ChemistryQuizService.isComplete(answers)) {
            return _buildEmptyState();
          }
          return _buildRadar(answers);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: cardCol,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.radar, size: 48, color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                'Build your chemistry profile',
                style: AppTextStyles.titleSm(color: textCol),
              ),
              const SizedBox(height: 8),
              Text(
                'Answer five quick questions to reveal your chemistry archetype and dimension radar.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySm(color: subCol),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Take Chemistry Quiz',
                icon: Icons.favorite_border,
                onPressed: _openQuiz,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    final textCol = ThemeController.textColor(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppColors.primary, size: 40),
            const SizedBox(height: 8),
            Text(
              'Your chemistry profile could not be loaded.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(color: textCol),
            ),
            TextButton(
              onPressed: () => setState(() => _answers = _loadAnswers()),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadar(List<int?> answers) {
    final textCol = ThemeController.textColor(context);
    final accentCol = ThemeController.accentColor(context);
    final borderCol = ThemeController.borderColor(context);
    final archetype = _archetypeFor(answers);

    final radarData = <String, double>{
      for (
        var index = 0;
        index < ChemistryQuizService.dimensions.length;
        index++
      )
        ChemistryQuizService.dimensions[index]: (answers[index]! - 1) / 4,
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Archetype Hero Card
          SoulMatchTechPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.radar_rounded,
                      color: Color(0xFF9BDBFF),
                      size: 17,
                    ),
                    const SizedBox(width: 7),
                    const Expanded(
                      child: Text(
                        'YOUR PERSONAL SIGNAL PROFILE',
                        style: TextStyle(
                          color: Color(0xFFB8DFFF),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .9,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .14),
                        ),
                      ),
                      child: const Text(
                        '5 AXES',
                        style: TextStyle(
                          color: Color(0xFFD7ECFF),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .7,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  archetype.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  archetype.subtitle,
                  style: const TextStyle(
                    color: Color(0xFFD2E1F0),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Radar Chart Card
          SoulMatchTechPanel(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
            child: Column(
              children: [
                const Text(
                  'CHEMISTRY PRIORITY RADAR',
                  style: TextStyle(
                    color: Color(0xFFB8DFFF),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: ChemistryRadarChart(attributes: radarData, size: 260),
                ),
                const SizedBox(height: 8),
                Text(
                  'Based on your self-reported chemistry priorities.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB7CDE0),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Text(
            'DIMENSION BREAKDOWN',
            style: AppTextStyles.labelCaps(color: accentCol),
          ),
          const SizedBox(height: 8),
          for (
            var index = 0;
            index < ChemistryQuizService.dimensions.length;
            index++
          ) ...[
            _buildDimensionTile(
              title: ChemistryQuizService.dimensions[index],
              percent: (answers[index]! - 1) * 25,
              desc: _descriptions[index],
              icon: _icons[index],
            ),
            if (index < ChemistryQuizService.dimensions.length - 1)
              const SizedBox(height: 8),
          ],
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Update Chemistry Answers',
            icon: Icons.edit_outlined,
            onPressed: _openQuiz,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(Icons.auto_awesome, color: accentCol, size: 17),
            label: Text('Back to SoulMatch', style: TextStyle(color: textCol)),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: borderCol),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _icons = [
    Icons.psychology,
    Icons.favorite_border,
    Icons.coffee_outlined,
    Icons.palette_outlined,
    Icons.handshake_outlined,
  ];

  Widget _buildDimensionTile({
    required String title,
    required int percent,
    required String desc,
    required IconData icon,
  }) {
    final textCol = ThemeController.textColor(context);
    final subCol = ThemeController.subtextColor(context);
    final cardCol = ThemeController.cardColor(context);
    final borderCol = ThemeController.borderColor(context);
    final accentCol = ThemeController.accentColor(context);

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
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentCol.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accentCol, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.bodySm(color: textCol)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$percent%',
                      style: AppTextStyles.labelSm(color: accentCol)
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: percent / 100.0,
                    minHeight: 5,
                    backgroundColor: ThemeController.surfaceLow(context),
                    valueColor: AlwaysStoppedAnimation<Color>(accentCol),
                  ),
                ),
                const SizedBox(height: 5),
                Text(desc, style: AppTextStyles.labelSm(color: subCol)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';
import '../widgets/vyom_text_field.dart';

class Step04AboutMeScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step04AboutMeScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step04AboutMeScreen> createState() => _Step04AboutMeScreenState();
}

class _Step04AboutMeScreenState extends State<Step04AboutMeScreen> {
  late final TextEditingController _shortBioController;
  late final TextEditingController _personalIntroController;
  late final TextEditingController _aboutMeController;
  late final TextEditingController _thingsIEnjoyController;
  late final TextEditingController _personalStrengthsController;
  late final TextEditingController _whatMakesHappyController;
  late final TextEditingController _idealWeekendController;
  late final TextEditingController _whatPeopleKnowController;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _shortBioController = TextEditingController(text: d?.shortBio ?? '');
    _personalIntroController = TextEditingController(
      text: d?.personalIntro ?? '',
    );
    _aboutMeController = TextEditingController(text: d?.aboutMe ?? '');
    _thingsIEnjoyController = TextEditingController(
      text: d?.thingsIEnjoy ?? '',
    );
    _personalStrengthsController = TextEditingController(
      text: d?.personalStrengths ?? '',
    );
    _whatMakesHappyController = TextEditingController(
      text: d?.whatMakesHappy ?? '',
    );
    _idealWeekendController = TextEditingController(
      text: d?.idealWeekend ?? '',
    );
    _whatPeopleKnowController = TextEditingController(
      text: d?.whatPeopleKnow ?? '',
    );
  }

  @override
  void dispose() {
    _shortBioController.dispose();
    _personalIntroController.dispose();
    _aboutMeController.dispose();
    _thingsIEnjoyController.dispose();
    _personalStrengthsController.dispose();
    _whatMakesHappyController.dispose();
    _idealWeekendController.dispose();
    _whatPeopleKnowController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    widget.data?.setStepData(4, {
      'shortBio': _shortBioController.text.trim(),
      'personalIntro': _personalIntroController.text.trim(),
      'aboutMe': _aboutMeController.text.trim(),
      'thingsIEnjoy': _thingsIEnjoyController.text.trim(),
      'personalStrengths': _personalStrengthsController.text.trim(),
      'whatMakesHappy': _whatMakesHappyController.text.trim(),
      'idealWeekend': _idealWeekendController.text.trim(),
      'whatPeopleKnow': _whatPeopleKnowController.text.trim(),
      'bio': _shortBioController.text.trim().isNotEmpty
          ? _shortBioController.text.trim()
          : _aboutMeController.text.trim(),
    });

    widget.onNext?.call();
  }

  Widget _buildFieldWithExample({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String example,
    required int maxLength,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VyomTextField(
          controller: controller,
          label: label,
          hint: hint,
          maxLength: maxLength,
          maxLines: maxLines,
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Example: "$example"',
            style: AppTextStyles.bodySm(
              color: AppColors.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 4,
      title: 'About Me',
      subtitle: 'Express your voice and perspectives. Helpful prompts below provide inspiration.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFieldWithExample(
            controller: _shortBioController,
            label: 'Short Bio (Quick Snapshot)',
            hint: 'A quick 1-2 sentence impression',
            example: 'Obsessed with warm cinematic lighting, brutalist architecture, and unmapped vinyl shops.',
            maxLength: 160,
            maxLines: 2,
          ),
          _buildFieldWithExample(
            controller: _personalIntroController,
            label: 'Personal Introduction',
            hint: 'What brings you to VYOM and what matters to you',
            example: 'Designing spatial experiences by day; exploring experimental tea houses and jazz records by night.',
            maxLength: 300,
            maxLines: 3,
          ),
          _buildFieldWithExample(
            controller: _aboutMeController,
            label: 'Detailed About Me',
            hint: 'A deeper look into your background and passions',
            example: 'Raised in Bangalore, studied architecture in Milan, now based in Mumbai. I believe good conversation is an art form.',
            maxLength: 500,
            maxLines: 4,
          ),
          _buildFieldWithExample(
            controller: _thingsIEnjoyController,
            label: 'Things I Enjoy',
            hint: 'Daily rituals, quiet joys, passions',
            example: 'First morning pour-over, unhurried gallery strolls, vintage film cameras, late-night deep talks.',
            maxLength: 300,
            maxLines: 2,
          ),
          _buildFieldWithExample(
            controller: _personalStrengthsController,
            label: 'Personal Strengths',
            hint: 'What friends value most about you',
            example: 'Calm under pressure, active listener, highly empathetic, and exceptionally loyal.',
            maxLength: 300,
            maxLines: 2,
          ),
          _buildFieldWithExample(
            controller: _whatMakesHappyController,
            label: 'What Makes Me Happy',
            hint: 'Simple pleasures or big moments',
            example: 'A rainy afternoon with Chet Baker on vinyl and no impending meetings.',
            maxLength: 300,
            maxLines: 2,
          ),
          _buildFieldWithExample(
            controller: _idealWeekendController,
            label: 'Ideal Weekend',
            hint: 'How you love spending Saturday and Sunday',
            example: 'Farmers market haul, cooking an elaborate dinner with friends, Sunday cycling through old alleys.',
            maxLength: 300,
            maxLines: 2,
          ),
          _buildFieldWithExample(
            controller: _whatPeopleKnowController,
            label: 'What People Should Know About Me',
            hint: 'A candid heads-up or green flag',
            example: 'I take a while to warm up in large crowds, but in 1-on-1 conversations, I am all in.',
            maxLength: 300,
            maxLines: 2,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

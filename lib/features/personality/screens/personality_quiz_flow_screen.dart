import 'package:flutter/material.dart';

import '../../../core/routes/route_names.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/buttons/primary_button.dart';

/// Interactive Personality Assessment Quiz Stepper
/// Feature Module 2: Dynamic Personality Assessment
class PersonalityQuizFlowScreen extends StatefulWidget {
  const PersonalityQuizFlowScreen({super.key});

  @override
  State<PersonalityQuizFlowScreen> createState() =>
      _PersonalityQuizFlowScreenState();
}

class _PersonalityQuizFlowScreenState extends State<PersonalityQuizFlowScreen> {
  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers = {};

  final List<Map<String, dynamic>> _questions = [
    {
      'category': 'ATTACHMENT & AUTONOMY',
      'question': 'When you experience an emotionally overwhelming day, what is your instinctive self-regulation instinct?',
      'options': [
        {
          'title': 'Autonomous Reflection',
          'desc': 'I prefer 1-2 hours of quiet alone time to process thoughts before opening up.',
        },
        {
          'title': 'Immediate Co-Regulation',
          'desc': 'I feel immediate relief by calling my partner to debrief and talk through it.',
        },
        {
          'title': 'Parallel Presence',
          'desc': 'I want to be in the same room with my partner, reading or resting without talking.',
        },
        {
          'title': 'Active Distraction',
          'desc': 'I channel intense energy into a physical workout, cooking, or studio work first.',
        },
      ],
    },
    {
      'category': 'CONFLICT & COMMUNICATION',
      'question': 'During a sensitive disagreement about future plans, how do you communicate best?',
      'options': [
        {
          'title': 'Measured & Analytical',
          'desc': 'I appreciate stepping back to examine core assumptions calmly without escalating.',
        },
        {
          'title': 'Spontaneous & Emotional',
          'desc': 'I believe in passionate authenticity and clearing the air immediately.',
        },
        {
          'title': 'Written / Deliberate',
          'desc': 'I prefer composing my thoughts in a message or letter to avoid reactive phrasing.',
        },
        {
          'title': 'Collaborative Problem-Solving',
          'desc': 'I treat conflicts as shared design puzzles with compromise as the goal.',
        },
      ],
    },
    {
      'category': 'VALUES & RELATIONSHIP HORIZON',
      'question': 'What single quality builds the deepest foundation of trust for you in romantic partnership?',
      'options': [
        {
          'title': 'Radical Transparency',
          'desc': 'Complete honesty, even when truths are uncomfortable or vulnerable.',
        },
        {
          'title': 'Consistent Reliability',
          'desc': 'Small daily actions matching stated promises and steady emotional predictability.',
        },
        {
          'title': 'Intellectual Depth',
          'desc': 'Mutual respect for each other\'s intellect, curious minds, and creative pursuits.',
        },
        {
          'title': 'Unconditional Acceptance',
          'desc': 'Being fully seen and embraced without feeling pressure to perform.',
        },
      ],
    },
    {
      'category': 'LIFESTYLE & PACING',
      'question': 'Your ideal weekend recharge cadence looks like:',
      'options': [
        {
          'title': 'Curated & Quiet',
          'desc': 'Slow morning espresso, bookshop walks, art gallery visit, and quiet dinner.',
        },
        {
          'title': 'Social & Dynamic',
          'desc': 'Dinner party with close friends, live music, and spontaneous city explorations.',
        },
        {
          'title': 'Nature & Outdoor Escape',
          'desc': 'Hiking trails, seaside breeze, disconnect from screens and city noise.',
        },
        {
          'title': 'Creative Studio Immersion',
          'desc': 'Deep work on personal projects, writing, designing, or music composition.',
        },
      ],
    },
    {
      'category': 'EMOTIONAL LOVE LANGUAGE',
      'question': 'Which gesture makes you feel profoundly cherished by someone you care about?',
      'options': [
        {
          'title': 'Undivided Attentive Presence',
          'desc': 'Leaving phones aside for deep, unhurried, eye-to-eye conversations.',
        },
        {
          'title': 'Thoughtful Acts of Care',
          'desc': 'Surprising you with something you mentioned offhandedly weeks ago.',
        },
        {
          'title': 'Verbal Affirmation & Depth',
          'desc': 'Articulate, genuine compliments on your character, vision, and heart.',
        },
        {
          'title': 'Physical Intimacy & Warmth',
          'desc': 'Gentle touch, holding hands, and cozy physical closeness throughout the day.',
        },
      ],
    },
    {
      'category': 'SYNTHESIS & INTENTION',
      'question': 'What are you fundamentally seeking in this chapter of your life through VYOM?',
      'options': [
        {
          'title': 'Enduring Life Partnership',
          'desc': 'A deep, conscious, committed relationship with shared long-term life vision.',
        },
        {
          'title': 'Soulful Romance',
          'desc': 'Passionate, emotionally profound romance grounded in intellectual chemistry.',
        },
        {
          'title': 'Mindful Exploration',
          'desc': 'Meeting exceptional, curated individuals with intention, letting organic chemistry guide.',
        },
        {
          'title': 'Creative Collaborative Muse',
          'desc': 'A partner who inspires creative breakthroughs and elevates personal ambition.',
        },
      ],
    },
  ];

  void _onNext() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      // Completed! Navigate to Results
      Navigator.pushReplacementNamed(context, RouteNames.personalityResults);
    }
  }

  void _onPrevious() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentQ = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;
    final selectedOption = _selectedAnswers[_currentIndex];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Question ${_currentIndex + 1} of ${_questions.length}',
          style: AppTextStyles.labelInteractive(color: AppColors.onSurface),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Linear Progress Bar
          LinearProgressIndicator(
            value: progress,
            backgroundColor: AppColors.primaryFixed.withValues(alpha: 0.4),
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 4,
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Category Tag
                  Container(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryFixed,
                        borderRadius: AppDimensions.roundedFull,
                      ),
                      child: Text(
                        currentQ['category'] as String,
                        style: AppTextStyles.labelCaps(color: AppColors.primary)
                            .copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Question Text
                  Text(
                    currentQ['question'] as String,
                    style: AppTextStyles.headlineSm(color: AppColors.onSurface),
                  ),
                  const SizedBox(height: 20),

                  // Option Cards
                  ...List.generate((currentQ['options'] as List).length, (idx) {
                    final option = (currentQ['options'] as List)[idx];
                    final isSelected = selectedOption == idx;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0),
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedAnswers[_currentIndex] = idx;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.surfaceContainerHigh
                                : Colors.white,
                            borderRadius: AppDimensions.roundedDefault,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.outlineVariant,
                              width: isSelected ? 1.8 : 0.8,
                            ),
                            boxShadow: isSelected
                                ? AppDimensions.roseGlowShadow
                                : AppDimensions.softShadow,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.surfaceContainerLow,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.outlineVariant,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(
                                        Icons.check,
                                        size: 16,
                                        color: Colors.white,
                                      )
                                    : Center(
                                        child: Text(
                                          String.fromCharCode(65 + idx),
                                          style: AppTextStyles.labelSm(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option['title'] as String,
                                      style:
                                          AppTextStyles.titleSm(
                                            color: AppColors.onSurface,
                                          ).copyWith(
                                            fontSize: 15,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      option['desc'] as String,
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
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),

          // Bottom Bar Navigation
          Container(
            padding: const EdgeInsets.all(AppDimensions.gutter),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: AppColors.outlineVariant, width: 0.8),
              ),
            ),
            child: Row(
              children: [
                if (_currentIndex > 0) ...[
                  OutlinedButton(
                    onPressed: _onPrevious,
                    style: OutlinedButton.styleFrom(
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppDimensions.roundedFull,
                      ),
                      side: const BorderSide(color: AppColors.outlineVariant),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    child: const Text('Back'),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: PrimaryButton(
                    text: _currentIndex == _questions.length - 1
                        ? 'Calculate Synthesis'
                        : 'Continue',
                    icon: _currentIndex == _questions.length - 1
                        ? Icons.auto_awesome
                        : Icons.arrow_forward,
                    onPressed: selectedOption != null ? _onNext : () {},
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step05PersonalityScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step05PersonalityScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step05PersonalityScreen> createState() =>
      _Step05PersonalityScreenState();
}

class _Step05PersonalityScreenState extends State<Step05PersonalityScreen> {
  String? _energyType;
  double _calmVsEnergetic = 3.0;
  double _spontaneousVsPlanner = 3.0;
  double _socialVsPrivate = 3.0;
  double _creativeVsAnalytical = 3.0;
  double _emotionalVsPractical = 3.0;

  String? _communicationStyle;
  String? _conflictStyle;
  String? _socialEnergy;
  final Set<String> _selectedLoveLanguages = {};
  final Set<String> _selectedValues = {};

  final List<String> _communicationStyles = [
    'Direct & clear',
    'Thoughtful & detailed',
    'Warm & expressive',
    'Good listener first',
    'Fun & playful',
  ];

  final List<String> _conflictStyles = [
    'Talk it out right away',
    'Take a short break, then talk',
    'Find a fair middle ground',
    'Stay calm and talk gently',
    'Need quiet time before talking',
  ];

  final List<String> _socialEnergies = [
    'Love big social events',
    'Prefer small close groups',
    'Best in 1-on-1 time',
    'Feel best with quiet time alone',
  ];

  final List<String> _loveLanguages = [
    'Words of Affirmation',
    'Quality Time',
    'Physical Touch',
    'Acts of Service',
    'Receiving Gifts',
  ];

  final List<String> _valuesList = [
    'Authenticity',
    'Intellectual Curiosity',
    'Kindness & Empathy',
    'Ambition & Drive',
    'Creativity & Art',
    'Independence',
    'Emotional Depth',
    'Loyalty',
    'Spontaneity',
    'Mindfulness',
    'Family',
    'Humor',
    'Personal Growth',
    'Health & Wellness',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _energyType = d?.energyType ?? 'Ambivert';
    _calmVsEnergetic = d?.calmVsEnergetic ?? 3.0;
    _spontaneousVsPlanner = d?.spontaneousVsPlanner ?? 3.0;
    _socialVsPrivate = d?.socialVsPrivate ?? 3.0;
    _creativeVsAnalytical = d?.creativeVsAnalytical ?? 3.0;
    _emotionalVsPractical = d?.emotionalVsPractical ?? 3.0;
    _communicationStyle = d?.communicationStyle;
    _conflictStyle = d?.conflictStyle;
    _socialEnergy = d?.socialEnergy;
    if (d?.loveLanguages != null) {
      _selectedLoveLanguages.addAll(d!.loveLanguages);
    }
    if (d?.personalValues != null) {
      _selectedValues.addAll(d!.personalValues);
    }
  }

  void _handleContinue() {
    widget.data?.setStepData(5, {
      'energyType': _energyType,
      'calmVsEnergetic': _calmVsEnergetic,
      'spontaneousVsPlanner': _spontaneousVsPlanner,
      'socialVsPrivate': _socialVsPrivate,
      'creativeVsAnalytical': _creativeVsAnalytical,
      'emotionalVsPractical': _emotionalVsPractical,
      'communicationStyle': _communicationStyle,
      'conflictStyle': _conflictStyle,
      'socialEnergy': _socialEnergy,
      'loveLanguages': _selectedLoveLanguages.toList(),
      'personalValues': _selectedValues.toList(),
    });

    widget.onNext?.call();
  }

  Widget _buildEnergyCard(
    String type,
    String title,
    String subtitle,
    IconData icon,
  ) {
    final isSelected = _energyType == type;
    return GestureDetector(
      onTap: () => setState(() => _energyType = type),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceContainerLow : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.outlineVariant,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected ? AppDimensions.softShadow : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primaryContainer
                    : AppColors.surfaceContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.titleSm(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _buildSpectrumSlider({
    required String leftLabel,
    required String rightLabel,
    required double value,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              leftLabel,
              style: AppTextStyles.bodySm(color: AppColors.onSurface),
            ),
            Text(
              rightLabel,
              style: AppTextStyles.bodySm(color: AppColors.onSurface),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.primary,
            inactiveTrackColor: AppColors.surfaceDim,
            thumbColor: AppColors.primary,
            overlayColor: AppColors.primary.withValues(alpha: 0.15),
            trackHeight: 4,
          ),
          child: Slider(
            value: value,
            min: 1.0,
            max: 5.0,
            divisions: 4,
            onChanged: onChanged,
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 5,
      title: 'Personality Profile',
      subtitle:
          'Share how you recharge, communicate, and navigate connections.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Legal & Transparency Notice
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: AppColors.tertiary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'These self-reported preferences power discovery recommendations. They do not claim to provide psychological or clinical diagnostics.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          Text(
            'Primary Energy Dynamic',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 12),
          _buildEnergyCard(
            'Introvert',
            'Introverted Recharge',
            'I recharge in quiet spaces and love deep 1-on-1 dialogue.',
            Icons.spa_outlined,
          ),
          _buildEnergyCard(
            'Extrovert',
            'Extroverted Velocity',
            'I thrive around people, social circles, and vibrant environments.',
            Icons.bolt_outlined,
          ),
          _buildEnergyCard(
            'Ambivert',
            'Fluid Ambivert Balance',
            'A harmonious blend depending on mood, people, and context.',
            Icons.balance_outlined,
          ),

          const SizedBox(height: 24),
          Text(
            'Behavioral Spectrums',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 16),
          _buildSpectrumSlider(
            leftLabel: 'Calm & Grounded',
            rightLabel: 'Energetic & Vibrant',
            value: _calmVsEnergetic,
            onChanged: (v) => setState(() => _calmVsEnergetic = v),
          ),
          _buildSpectrumSlider(
            leftLabel: 'Spontaneous & Free',
            rightLabel: 'Structured & Planner',
            value: _spontaneousVsPlanner,
            onChanged: (v) => setState(() => _spontaneousVsPlanner = v),
          ),
          _buildSpectrumSlider(
            leftLabel: 'Private & Guarded',
            rightLabel: 'Open & Social',
            value: _socialVsPrivate,
            onChanged: (v) => setState(() => _socialVsPrivate = v),
          ),
          _buildSpectrumSlider(
            leftLabel: 'Creative & Intuitive',
            rightLabel: 'Analytical & Methodical',
            value: _creativeVsAnalytical,
            onChanged: (v) => setState(() => _creativeVsAnalytical = v),
          ),
          _buildSpectrumSlider(
            leftLabel: 'Emotional Resonance',
            rightLabel: 'Pragmatic Logic',
            value: _emotionalVsPractical,
            onChanged: (v) => setState(() => _emotionalVsPractical = v),
          ),

          const SizedBox(height: 20),
          Text(
            'Communication Style (Optional)',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _communicationStyles.map((style) {
              final isSelected = _communicationStyle == style;
              return ChoiceChip(
                label: Text(style),
                selected: isSelected,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (selected) => setState(
                  () => _communicationStyle = selected ? style : null,
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Text(
            'Conflict Resolution (Optional)',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _conflictStyles.map((style) {
              final isSelected = _conflictStyle == style;
              return ChoiceChip(
                label: Text(style),
                selected: isSelected,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (selected) =>
                    setState(() => _conflictStyle = selected ? style : null),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Text(
            'Social Energy Preference (Optional)',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _socialEnergies.map((energy) {
              final isSelected = _socialEnergy == energy;
              return ChoiceChip(
                label: Text(energy),
                selected: isSelected,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSelected ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (selected) =>
                    setState(() => _socialEnergy = selected ? energy : null),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Text(
            'Love Languages (Optional)',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _loveLanguages.map((lang) {
              final isSelected = _selectedLoveLanguages.contains(lang);
              return FilterChip(
                label: Text(lang),
                selected: isSelected,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedLoveLanguages.add(lang);
                    } else {
                      _selectedLoveLanguages.remove(lang);
                    }
                  });
                },
              );
            }).toList(),
          ),

          const SizedBox(height: 20),
          Text(
            'Core Personal Values (Choose up to 5)',
            style: AppTextStyles.titleSm(color: AppColors.onSurface),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _valuesList.map((val) {
              final isSelected = _selectedValues.contains(val);
              return FilterChip(
                label: Text(val),
                selected: isSelected,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      if (_selectedValues.length < 5) {
                        _selectedValues.add(val);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'You can choose up to 5 personal values',
                            ),
                          ),
                        );
                      }
                    } else {
                      _selectedValues.remove(val);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

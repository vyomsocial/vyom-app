import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step07LifestyleScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step07LifestyleScreen({super.key, this.data, this.onNext, this.onBack});

  @override
  State<Step07LifestyleScreen> createState() => _Step07LifestyleScreenState();
}

class _Step07LifestyleScreenState extends State<Step07LifestyleScreen> {
  String? _routineType;
  String? _fitnessFrequency;
  final Set<String> _foodPreferences = {};
  String? _petPreference;
  String? _travelFrequency;
  String? _socializingFrequency;
  String? _weekendLifestyle;
  String? _smokingPreference;
  String? _alcoholPreference;
  String? _workLifeBalance;

  final List<String> _routineOptions = [
    'Early Bird (5 AM - 7 AM)',
    'Night Owl (Late Midnight)',
    'Balanced Circadian Rhythm',
    'Varies by project & mood',
  ];

  final List<String> _fitnessOptions = [
    'Daily discipline',
    '3-4 times a week',
    'Weekend warrior',
    'Occasional leisurely walks',
    'Currently recharging',
  ];

  final List<String> _foodOptions = [
    'Vegetarian',
    'Vegan / Plant-based',
    'Pescatarian',
    'Omnivore / Non-veg',
    'Jain Dietary',
    'Halal',
    'Gluten-Free',
    'Passionate foodie / anything goes',
  ];

  final List<String> _petOptions = [
    'Dog lover & guardian',
    'Cat lover & guardian',
    'Love all animals',
    'Allergic to animal fur',
    'No pets currently',
  ];

  final List<String> _travelOptions = [
    'Frequent nomad / flight hopper',
    'Quarterly curated retreats',
    'Once or twice a year',
    'Local staycation lover',
    'Comfortable homebody',
  ];

  final List<String> _socializingOptions = [
    'High-frequency socialite',
    'Balanced (1-2 events weekly)',
    'Selective & intimate',
    'Quiet home sanctuaries',
  ];

  final List<String> _weekendOptions = [
    'Cultural events & private supper clubs',
    'Outdoor trails & mountain hikes',
    'Quiet reading & vinyl records',
    'Productive creative deep-dives',
    'Spontaneous day trips',
  ];

  final List<String> _sensitiveSmoking = [
    'Non-smoker',
    'Social cigar / hookah',
    'Occasional',
    'Regular smoker',
    'Prefer not to disclose',
  ];

  final List<String> _sensitiveAlcohol = [
    'Teetotaler / Non-drinker',
    'Natural wine / craft cocktail enthusiast',
    'Social events only',
    'Moderate consumer',
    'Prefer not to disclose',
  ];

  final List<String> _workLifeOptions = [
    'High ambition / Startup velocity',
    'Strict 6 PM boundary',
    'Integrated flexible harmony',
    'Freelance fluid cadence',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _routineType = d?.routineType;
    _fitnessFrequency = d?.fitnessFrequency;
    if (d?.foodPreferences != null) _foodPreferences.addAll(d!.foodPreferences);
    _petPreference = d?.petPreference;
    _travelFrequency = d?.travelFrequency;
    _socializingFrequency = d?.socializingFrequency;
    _weekendLifestyle = d?.weekendLifestyle;
    _smokingPreference = d?.smokingPreference;
    _alcoholPreference = d?.alcoholPreference;
    _workLifeBalance = d?.workLifeBalance;
  }

  void _handleContinue() {
    widget.data?.setStepData(7, {
      'routineType': _routineType,
      'fitnessFrequency': _fitnessFrequency,
      'foodPreferences': _foodPreferences.toList(),
      'petPreference': _petPreference,
      'travelFrequency': _travelFrequency,
      'socializingFrequency': _socializingFrequency,
      'weekendLifestyle': _weekendLifestyle,
      'smokingPreference': _smokingPreference,
      'alcoholPreference': _alcoholPreference,
      'workLifeBalance': _workLifeBalance,
    });

    widget.onNext?.call();
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        title,
        style: AppTextStyles.titleSm(color: AppColors.onSurface),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OnboardingScaffold(
      stepNumber: 7,
      title: 'Lifestyle & Habits',
      subtitle: 'All fields in this section are completely optional. Only share what makes you feel comfortable.',
      showSkip: true,
      onSkip: () => widget.onNext?.call(),
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader('Circadian Rhythm & Daily Routine'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _routineOptions.map((opt) {
              final isSel = _routineType == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _routineType = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Fitness & Activity Cadence'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _fitnessOptions.map((opt) {
              final isSel = _fitnessFrequency == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _fitnessFrequency = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Food & Dietary Preferences (Multi-Select)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _foodOptions.map((opt) {
              final isSel = _foodPreferences.contains(opt);
              return FilterChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (s) {
                  setState(() {
                    if (s) {
                      _foodPreferences.add(opt);
                    } else {
                      _foodPreferences.remove(opt);
                    }
                  });
                },
              );
            }).toList(),
          ),

          _buildSectionHeader('Pet Companionship'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _petOptions.map((opt) {
              final isSel = _petPreference == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _petPreference = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Travel & Escape Velocity'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _travelOptions.map((opt) {
              final isSel = _travelFrequency == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _travelFrequency = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Socializing Frequency'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _socializingOptions.map((opt) {
              final isSel = _socializingFrequency == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _socializingFrequency = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Typical Weekend Mood'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _weekendOptions.map((opt) {
              final isSel = _weekendLifestyle == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _weekendLifestyle = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Smoking (Optional & Private)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sensitiveSmoking.map((opt) {
              final isSel = _smokingPreference == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _smokingPreference = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Alcohol & Cocktails (Optional & Private)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sensitiveAlcohol.map((opt) {
              final isSel = _alcoholPreference == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _alcoholPreference = s ? opt : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Work-Life Equilibrium'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _workLifeOptions.map((opt) {
              final isSel = _workLifeBalance == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) =>
                    setState(() => _workLifeBalance = s ? opt : null),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

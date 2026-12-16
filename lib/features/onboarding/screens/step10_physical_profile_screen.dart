import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';
import '../widgets/vyom_text_field.dart';

class Step10PhysicalProfileScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step10PhysicalProfileScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step10PhysicalProfileScreen> createState() =>
      _Step10PhysicalProfileScreenState();
}

class _Step10PhysicalProfileScreenState
    extends State<Step10PhysicalProfileScreen> {
  late final TextEditingController _heightController;
  String? _hairColor;
  String? _eyeColor;
  final Set<String> _fashionStyles = {};
  final Set<String> _fitnessInterests = {};
  final Set<String> _appearanceTags = {};

  final List<String> _hairColors = [
    'Black',
    'Dark Brown',
    'Chestnut Brown',
    'Auburn / Copper',
    'Blonde',
    'Silver / Grey',
    'Vibrant / Dyed',
    'Bald / Shaved',
    'Prefer not to say',
  ];

  final List<String> _eyeColors = [
    'Deep Brown',
    'Hazel',
    'Amber',
    'Green',
    'Blue',
    'Grey',
    'Prefer not to say',
  ];

  final List<String> _styles = [
    'Minimalist & Tailored',
    'Monochrome & Dark Chic',
    'Vintage & Heritage Denim',
    'Contemporary Streetwear',
    'Classic Elegance',
    'Bohemian Eclectic',
    'Athleisure & Performance',
    'Avant-Garde & Brutalist',
  ];

  final List<String> _fitness = [
    'Strength & Conditioning',
    'Ashtanga / Vinyasa Yoga',
    'Trail & Marathon Running',
    'Pilates',
    'Cycling & Velo',
    'Swimming',
    'Bouldering / Climbing',
    'Martial Arts / Boxing',
  ];

  final List<String> _tags = [
    'Tall stature',
    'Petite',
    'Athletic build',
    'Curvy',
    'Lean & slender',
    'Warm smile',
    'Tattoos & body art',
    'Glasses wearer',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _heightController = TextEditingController(text: d?.heightCm ?? '');
    _hairColor = d?.hairColor;
    _eyeColor = d?.eyeColor;
    if (d?.fashionStyles != null) {
      _fashionStyles.addAll(d!.fashionStyles);
    }
    if (d?.fitnessInterests != null) {
      _fitnessInterests.addAll(d!.fitnessInterests);
    }
    if (d?.appearanceTags != null) {
      _appearanceTags.addAll(d!.appearanceTags);
    }
  }

  @override
  void dispose() {
    _heightController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    widget.data?.setStepData(10, {
      'heightCm': _heightController.text.trim(),
      'hairColor': _hairColor,
      'eyeColor': _eyeColor,
      'fashionStyles': _fashionStyles.toList(),
      'fitnessInterests': _fitnessInterests.toList(),
      'appearanceTags': _appearanceTags.toList(),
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
      stepNumber: 10,
      title: 'Physical Profile & Style',
      subtitle: 'Entirely optional. We never require physical measurements or compulsory appearance disclosures.',
      showSkip: true,
      onSkip: () => widget.onNext?.call(),
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Guidance banner
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.tertiary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Body positivity & dignity: You have complete freedom to leave any or all of these fields empty.',
                    style: AppTextStyles.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildSectionHeader('Height (Optional)'),
          VyomTextField(
            controller: _heightController,
            label: 'Height',
            hint: 'e.g. 175 cm or 5 ft 9 in',
            keyboardType: TextInputType.text,
          ),

          _buildSectionHeader('Hair Aesthetic (Optional)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _hairColors.map((hc) {
              final isSel = _hairColor == hc;
              return ChoiceChip(
                label: Text(hc),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) => setState(() => _hairColor = s ? hc : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Eye Color (Optional)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _eyeColors.map((ec) {
              final isSel = _eyeColor == ec;
              return ChoiceChip(
                label: Text(ec),
                selected: isSel,
                selectedColor: AppColors.primaryContainer,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.onSurface,
                ),
                onSelected: (s) => setState(() => _eyeColor = s ? ec : null),
              );
            }).toList(),
          ),

          _buildSectionHeader('Fashion & Sartorial Style (Optional)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _styles.map((st) {
              final isSel = _fashionStyles.contains(st);
              return FilterChip(
                label: Text(st),
                selected: isSel,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (s) {
                  setState(() {
                    if (s) {
                      _fashionStyles.add(st);
                    } else {
                      _fashionStyles.remove(st);
                    }
                  });
                },
              );
            }).toList(),
          ),

          _buildSectionHeader('Fitness Activities (Optional)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _fitness.map((fit) {
              final isSel = _fitnessInterests.contains(fit);
              return FilterChip(
                label: Text(fit),
                selected: isSel,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (s) {
                  setState(() {
                    if (s) {
                      _fitnessInterests.add(fit);
                    } else {
                      _fitnessInterests.remove(fit);
                    }
                  });
                },
              );
            }).toList(),
          ),

          _buildSectionHeader('Self-Selected Aesthetic Tags (Optional)'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _tags.map((tag) {
              final isSel = _appearanceTags.contains(tag);
              return FilterChip(
                label: Text(tag),
                selected: isSel,
                selectedColor: AppColors.primaryFixed,
                checkmarkColor: AppColors.primary,
                onSelected: (s) {
                  setState(() {
                    if (s) {
                      _appearanceTags.add(tag);
                    } else {
                      _appearanceTags.remove(tag);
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

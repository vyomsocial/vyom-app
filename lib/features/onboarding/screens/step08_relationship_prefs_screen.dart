import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/adult_eligibility.dart';
import '../data/onboarding_data.dart';
import '../widgets/onboarding_scaffold.dart';

class Step08RelationshipPrefsScreen extends StatefulWidget {
  final OnboardingData? data;
  final VoidCallback? onNext;
  final VoidCallback? onBack;

  const Step08RelationshipPrefsScreen({
    super.key,
    this.data,
    this.onNext,
    this.onBack,
  });

  @override
  State<Step08RelationshipPrefsScreen> createState() =>
      _Step08RelationshipPrefsScreenState();
}

class _Step08RelationshipPrefsScreenState
    extends State<Step08RelationshipPrefsScreen> {
  String? _relationshipIntention;
  RangeValues _preferredAgeRange = const RangeValues(21, 35);
  double _preferredDistanceKm = 50.0;
  final Set<String> _preferredGenders = {};
  String? _relationshipPace;
  String? _communicationPreference;
  String? _idealFirstDate;
  final Set<String> _relationshipValues = {};
  final Set<String> _partnerQualities = {};
  final Set<String> _dealBreakers = {};
  String? _futureGoals;

  final List<Map<String, dynamic>> _intentions = [
    {
      'title': 'Long-term Relationship',
      'subtitle': 'Looking for a committed partner',
      'icon': Icons.favorite_rounded,
    },
    {
      'title': 'Marriage-oriented Connection',
      'subtitle': 'Ready to build a life together',
      'icon': Icons.diamond_rounded,
    },
    {
      'title': 'Serious Dating',
      'subtitle': 'Dating with focus and genuine care',
      'icon': Icons.auto_awesome_rounded,
    },
    {
      'title': 'Casual Dating',
      'subtitle': 'Keeping things relaxed and seeing how it goes',
      'icon': Icons.local_fire_department_rounded,
    },
    {
      'title': 'Friendship First',
      'subtitle': 'Starting as friends and letting it grow',
      'icon': Icons.handshake_rounded,
    },
    {
      'title': 'Social Connections',
      'subtitle': 'Meeting new people and growing my circle',
      'icon': Icons.groups_rounded,
    },
    {
      'title': 'Still Figuring It Out',
      'subtitle': 'Open to seeing where a connection leads',
      'icon': Icons.explore_rounded,
    },
  ];

  final List<String> _genders = [
    'Women',
    'Men',
    'Non-binary people',
    'Open to all genders',
  ];

  final List<String> _paces = [
    'Slow, thoughtful, intentional',
    'Moderate, balanced cadence',
    'Go with the flow',
    'Fast when mutual spark hits',
  ];

  final List<String> _communicationPreferences = [
    'Daily thoughtful texting',
    'Spontaneous evening phone calls',
    'FaceTime / Video calls',
    'Few quality messages over quantity',
    'In-person presence prioritized',
  ];

  final List<String> _firstDates = [
    'Quiet architectural coffee bar',
    'Dimly lit wine lounge & vinyl',
    'Contemporary art gallery walk',
    'Private supper club dinner',
    'Sunset coastal walk',
    'Bookstore & tea exploration',
  ];

  final List<String> _coreValues = [
    'Radical Honesty',
    'Intellectual Chemistry',
    'Emotional Maturity',
    'Mutual Ambition',
    'Playfulness & Laughter',
    'Kindness & Compassion',
    'Independence & Space',
    'Financial Wisdom',
    'Creativity',
  ];

  final List<String> _qualities = [
    'Emotionally available',
    'Intellectually curious',
    'Passionate about their craft',
    'Warm and attentive',
    'Great conversationalist',
    'Grounded and calm',
    'Adventurous spirit',
    'Humorous and witty',
  ];

  final List<String> _dealBreakersList = [
    'Dishonesty / Lack of integrity',
    'Flakiness & poor communication',
    'Smoking / Heavy substance use',
    'Lack of ambition or curiosity',
    'Disrespectful to service staff',
    'Incompatible core life goals',
  ];

  final List<String> _futureGoalsList = [
    'Want children in the future',
    'Open to children',
    'Do not want children',
    'Have children already',
    'Undecided / open to dialogue',
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _relationshipIntention =
        d?.relationshipIntention ?? 'Long-term Relationship';
    if (d != null) {
      _preferredAgeRange = RangeValues(
        d.preferredAgeMin.toDouble().clamp(18, 65),
        d.preferredAgeMax.toDouble().clamp(18, 65),
      );
      _preferredDistanceKm = d.preferredDistanceKm.toDouble().clamp(5, 200);
    }
    if (d?.preferredGenders != null) {
      _preferredGenders.addAll(d!.preferredGenders);
    }
    _relationshipPace = d?.relationshipPace;
    _communicationPreference = d?.communicationPreference;
    _idealFirstDate = d?.idealFirstDate;
    if (d?.relationshipValues != null) {
      _relationshipValues.addAll(d!.relationshipValues);
    }
    if (d?.partnerQualities != null) {
      _partnerQualities.addAll(d!.partnerQualities);
    }
    if (d?.dealBreakers != null) {
      _dealBreakers.addAll(d!.dealBreakers);
    }
    _futureGoals = d?.futureGoals;
  }

  void _handleContinue() {
    if (AdultEligibility.isTeen(widget.data?.dateOfBirth)) {
      widget.data?.setStepData(8, {'relationshipIntention': null});
      widget.onNext?.call();
      return;
    }
    widget.data?.setStepData(8, {
      'relationshipIntention': _relationshipIntention,
      'preferredAgeMin': _preferredAgeRange.start.round(),
      'preferredAgeMax': _preferredAgeRange.end.round(),
      'preferredDistanceKm': _preferredDistanceKm.round(),
      'preferredGenders': _preferredGenders.toList(),
      'relationshipPace': _relationshipPace,
      'communicationPreference': _communicationPreference,
      'idealFirstDate': _idealFirstDate,
      'relationshipValues': _relationshipValues.toList(),
      'partnerQualities': _partnerQualities.toList(),
      'dealBreakers': _dealBreakers.toList(),
      'futureGoals': _futureGoals,
    });

    widget.onNext?.call();
  }

  Widget _buildIntentionCard(Map<String, dynamic> item) {
    final title = item['title'] as String;
    final subtitle = item['subtitle'] as String;
    final icon = item['icon'] as IconData;
    final isSelected = _relationshipIntention == title;

    return GestureDetector(
      onTap: () => setState(() => _relationshipIntention = title),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceContainerLow : Colors.white,
          borderRadius: BorderRadius.circular(14),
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
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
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
                  const SizedBox(height: 2),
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

  @override
  Widget build(BuildContext context) {
    final isTeen = AdultEligibility.isTeen(widget.data?.dateOfBirth);
    return OnboardingScaffold(
      stepNumber: 8,
      title: isTeen ? 'Social Preferences' : 'Relationship Preferences',
      subtitle: isTeen ? 'Dating preferences are unavailable in Teen Mode.' : 'Clarify what you are seeking. Sensitive details are kept strictly private by default.',
      onNext: _handleContinue,
      onBack: widget.onBack,
      child: isTeen
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Teen Mode includes social features only. Continue to choose approved social discovery options.',
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Privacy Note Banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Private by Default: Your age preferences, distance filters, and deal-breakers are never shown on your public profile.',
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
                  'Relationship Intention',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 12),
                ..._intentions.map(_buildIntentionCard),

                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Preferred Age Range',
                      style: AppTextStyles.titleSm(color: AppColors.onSurface),
                    ),
                    Text(
                      '${_preferredAgeRange.start.round()} – ${_preferredAgeRange.end.round()} yrs',
                      style: AppTextStyles.titleSm(color: AppColors.primary),
                    ),
                  ],
                ),
                RangeSlider(
                  values: _preferredAgeRange,
                  min: 18,
                  max: 65,
                  divisions: 47,
                  activeColor: AppColors.primary,
                  inactiveColor: AppColors.surfaceDim,
                  onChanged: (vals) =>
                      setState(() => _preferredAgeRange = vals),
                ),

                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Maximum Distance',
                      style: AppTextStyles.titleSm(color: AppColors.onSurface),
                    ),
                    Text(
                      '${_preferredDistanceKm.round()} km',
                      style: AppTextStyles.titleSm(color: AppColors.primary),
                    ),
                  ],
                ),
                Slider(
                  value: _preferredDistanceKm,
                  min: 5,
                  max: 200,
                  divisions: 39,
                  activeColor: AppColors.primary,
                  inactiveColor: AppColors.surfaceDim,
                  onChanged: (v) => setState(() => _preferredDistanceKm = v),
                ),

                const SizedBox(height: 16),
                Text(
                  'Interested in Meeting',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _genders.map((g) {
                    final isSel = _preferredGenders.contains(g);
                    return FilterChip(
                      label: Text(g),
                      selected: isSel,
                      selectedColor: AppColors.primaryFixed,
                      checkmarkColor: AppColors.primary,
                      onSelected: (s) {
                        setState(() {
                          if (s) {
                            _preferredGenders.add(g);
                          } else {
                            _preferredGenders.remove(g);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Preferred Relationship Pace',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paces.map((p) {
                    final isSel = _relationshipPace == p;
                    return ChoiceChip(
                      label: Text(p),
                      selected: isSel,
                      selectedColor: AppColors.primaryContainer,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppColors.onSurface,
                      ),
                      onSelected: (s) =>
                          setState(() => _relationshipPace = s ? p : null),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Communication Preference',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _communicationPreferences.map((c) {
                    final isSel = _communicationPreference == c;
                    return ChoiceChip(
                      label: Text(c),
                      selected: isSel,
                      selectedColor: AppColors.primaryContainer,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppColors.onSurface,
                      ),
                      onSelected: (s) => setState(
                        () => _communicationPreference = s ? c : null,
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Ideal First Date Setting',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _firstDates.map((f) {
                    final isSel = _idealFirstDate == f;
                    return ChoiceChip(
                      label: Text(f),
                      selected: isSel,
                      selectedColor: AppColors.primaryContainer,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppColors.onSurface,
                      ),
                      onSelected: (s) =>
                          setState(() => _idealFirstDate = s ? f : null),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Non-Negotiable Core Values (Max 3)',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _coreValues.map((v) {
                    final isSel = _relationshipValues.contains(v);
                    return FilterChip(
                      label: Text(v),
                      selected: isSel,
                      selectedColor: AppColors.primaryFixed,
                      checkmarkColor: AppColors.primary,
                      onSelected: (s) {
                        setState(() {
                          if (s) {
                            if (_relationshipValues.length < 3) {
                              _relationshipValues.add(v);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'You can choose up to 3 core relationship values',
                                  ),
                                ),
                              );
                            }
                          } else {
                            _relationshipValues.remove(v);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Qualities Admired in a Partner (Max 4)',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _qualities.map((q) {
                    final isSel = _partnerQualities.contains(q);
                    return FilterChip(
                      label: Text(q),
                      selected: isSel,
                      selectedColor: AppColors.primaryFixed,
                      checkmarkColor: AppColors.primary,
                      onSelected: (s) {
                        setState(() {
                          if (s) {
                            if (_partnerQualities.length < 4) {
                              _partnerQualities.add(q);
                            }
                          } else {
                            _partnerQualities.remove(q);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Potential Deal-Breakers (Optional)',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _dealBreakersList.map((db) {
                    final isSel = _dealBreakers.contains(db);
                    return FilterChip(
                      label: Text(db),
                      selected: isSel,
                      selectedColor: AppColors.primaryFixed,
                      checkmarkColor: AppColors.primary,
                      onSelected: (s) {
                        setState(() {
                          if (s) {
                            _dealBreakers.add(db);
                          } else {
                            _dealBreakers.remove(db);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),
                Text(
                  'Future Family & Life Goals',
                  style: AppTextStyles.titleSm(color: AppColors.onSurface),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _futureGoalsList.map((fg) {
                    final isSel = _futureGoals == fg;
                    return ChoiceChip(
                      label: Text(fg),
                      selected: isSel,
                      selectedColor: AppColors.primaryContainer,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppColors.onSurface,
                      ),
                      onSelected: (s) =>
                          setState(() => _futureGoals = s ? fg : null),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

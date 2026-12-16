/// Personality profile — traits and communication preferences.
class PersonalityProfile {
  final String userId;

  /// 'introvert', 'extrovert', or 'ambivert'
  final String? energyType;

  /// 1–5 scale sliders
  final int? calmVsEnergetic;
  final int? spontaneousVsPlanner;
  final int? socialVsPrivate;
  final int? creativeVsAnalytical;
  final int? emotionalVsPractical;

  final String? communicationStyle;
  final String? conflictStyle;
  final String? socialEnergy;
  final List<String> loveLanguages;
  final List<String> personalValues;

  const PersonalityProfile({
    required this.userId,
    this.energyType,
    this.calmVsEnergetic,
    this.spontaneousVsPlanner,
    this.socialVsPrivate,
    this.creativeVsAnalytical,
    this.emotionalVsPractical,
    this.communicationStyle,
    this.conflictStyle,
    this.socialEnergy,
    this.loveLanguages = const [],
    this.personalValues = const [],
  });

  factory PersonalityProfile.fromJson(Map<String, dynamic> json) {
    return PersonalityProfile(
      userId: json['user_id'] as String,
      energyType: json['energy_type'] as String?,
      calmVsEnergetic: json['calm_vs_energetic'] as int?,
      spontaneousVsPlanner: json['spontaneous_vs_planner'] as int?,
      socialVsPrivate: json['social_vs_private'] as int?,
      creativeVsAnalytical: json['creative_vs_analytical'] as int?,
      emotionalVsPractical: json['emotional_vs_practical'] as int?,
      communicationStyle: json['communication_style'] as String?,
      conflictStyle: json['conflict_style'] as String?,
      socialEnergy: json['social_energy'] as String?,
      loveLanguages:
          (json['love_languages'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      personalValues:
          (json['personal_values'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'energy_type': energyType,
    'calm_vs_energetic': calmVsEnergetic,
    'spontaneous_vs_planner': spontaneousVsPlanner,
    'social_vs_private': socialVsPrivate,
    'creative_vs_analytical': creativeVsAnalytical,
    'emotional_vs_practical': emotionalVsPractical,
    'communication_style': communicationStyle,
    'conflict_style': conflictStyle,
    'social_energy': socialEnergy,
    'love_languages': loveLanguages,
    'personal_values': personalValues,
  };

  PersonalityProfile copyWith({
    String? userId,
    Object? energyType = _ppSentinel,
    Object? calmVsEnergetic = _ppSentinel,
    Object? spontaneousVsPlanner = _ppSentinel,
    Object? socialVsPrivate = _ppSentinel,
    Object? creativeVsAnalytical = _ppSentinel,
    Object? emotionalVsPractical = _ppSentinel,
    Object? communicationStyle = _ppSentinel,
    Object? conflictStyle = _ppSentinel,
    Object? socialEnergy = _ppSentinel,
    List<String>? loveLanguages,
    List<String>? personalValues,
  }) {
    return PersonalityProfile(
      userId: userId ?? this.userId,
      energyType: energyType == _ppSentinel
          ? this.energyType
          : energyType as String?,
      calmVsEnergetic: calmVsEnergetic == _ppSentinel
          ? this.calmVsEnergetic
          : calmVsEnergetic as int?,
      spontaneousVsPlanner: spontaneousVsPlanner == _ppSentinel
          ? this.spontaneousVsPlanner
          : spontaneousVsPlanner as int?,
      socialVsPrivate: socialVsPrivate == _ppSentinel
          ? this.socialVsPrivate
          : socialVsPrivate as int?,
      creativeVsAnalytical: creativeVsAnalytical == _ppSentinel
          ? this.creativeVsAnalytical
          : creativeVsAnalytical as int?,
      emotionalVsPractical: emotionalVsPractical == _ppSentinel
          ? this.emotionalVsPractical
          : emotionalVsPractical as int?,
      communicationStyle: communicationStyle == _ppSentinel
          ? this.communicationStyle
          : communicationStyle as String?,
      conflictStyle: conflictStyle == _ppSentinel
          ? this.conflictStyle
          : conflictStyle as String?,
      socialEnergy: socialEnergy == _ppSentinel
          ? this.socialEnergy
          : socialEnergy as String?,
      loveLanguages: loveLanguages ?? this.loveLanguages,
      personalValues: personalValues ?? this.personalValues,
    );
  }
}

const _ppSentinel = Object();

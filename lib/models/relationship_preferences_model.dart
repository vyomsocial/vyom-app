/// Relationship preferences — matching criteria and partner preferences.
class RelationshipPreferences {
  final String userId;
  final String? relationshipIntention;
  final int preferredAgeMin;
  final int preferredAgeMax;
  final int preferredDistanceKm;
  final List<String> preferredGenders;
  final String? relationshipPace;
  final String? communicationPreference;
  final String? idealFirstDate;
  final List<String> relationshipValues;
  final List<String> partnerQualities;
  final List<String> dealBreakers;
  final String? futureGoals;

  const RelationshipPreferences({
    required this.userId,
    this.relationshipIntention,
    this.preferredAgeMin = 18,
    this.preferredAgeMax = 45,
    this.preferredDistanceKm = 50,
    this.preferredGenders = const [],
    this.relationshipPace,
    this.communicationPreference,
    this.idealFirstDate,
    this.relationshipValues = const [],
    this.partnerQualities = const [],
    this.dealBreakers = const [],
    this.futureGoals,
  });

  factory RelationshipPreferences.fromJson(Map<String, dynamic> json) {
    return RelationshipPreferences(
      userId: json['user_id'] as String,
      relationshipIntention: json['relationship_intention'] as String?,
      preferredAgeMin: json['preferred_age_min'] as int? ?? 18,
      preferredAgeMax: json['preferred_age_max'] as int? ?? 45,
      preferredDistanceKm: json['preferred_distance_km'] as int? ?? 50,
      preferredGenders:
          (json['preferred_genders'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      relationshipPace: json['relationship_pace'] as String?,
      communicationPreference: json['communication_preference'] as String?,
      idealFirstDate: json['ideal_first_date'] as String?,
      relationshipValues:
          (json['relationship_values'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      partnerQualities:
          (json['partner_qualities'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      dealBreakers:
          (json['deal_breakers'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      futureGoals: json['future_goals'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'relationship_intention': relationshipIntention,
    'preferred_age_min': preferredAgeMin,
    'preferred_age_max': preferredAgeMax,
    'preferred_distance_km': preferredDistanceKm,
    'preferred_genders': preferredGenders,
    'relationship_pace': relationshipPace,
    'communication_preference': communicationPreference,
    'ideal_first_date': idealFirstDate,
    'relationship_values': relationshipValues,
    'partner_qualities': partnerQualities,
    'deal_breakers': dealBreakers,
    'future_goals': futureGoals,
  };

  RelationshipPreferences copyWith({
    String? userId,
    Object? relationshipIntention = _rpSentinel,
    int? preferredAgeMin,
    int? preferredAgeMax,
    int? preferredDistanceKm,
    List<String>? preferredGenders,
    Object? relationshipPace = _rpSentinel,
    Object? communicationPreference = _rpSentinel,
    Object? idealFirstDate = _rpSentinel,
    List<String>? relationshipValues,
    List<String>? partnerQualities,
    List<String>? dealBreakers,
    Object? futureGoals = _rpSentinel,
  }) {
    return RelationshipPreferences(
      userId: userId ?? this.userId,
      relationshipIntention: relationshipIntention == _rpSentinel
          ? this.relationshipIntention
          : relationshipIntention as String?,
      preferredAgeMin: preferredAgeMin ?? this.preferredAgeMin,
      preferredAgeMax: preferredAgeMax ?? this.preferredAgeMax,
      preferredDistanceKm: preferredDistanceKm ?? this.preferredDistanceKm,
      preferredGenders: preferredGenders ?? this.preferredGenders,
      relationshipPace: relationshipPace == _rpSentinel
          ? this.relationshipPace
          : relationshipPace as String?,
      communicationPreference: communicationPreference == _rpSentinel
          ? this.communicationPreference
          : communicationPreference as String?,
      idealFirstDate: idealFirstDate == _rpSentinel
          ? this.idealFirstDate
          : idealFirstDate as String?,
      relationshipValues: relationshipValues ?? this.relationshipValues,
      partnerQualities: partnerQualities ?? this.partnerQualities,
      dealBreakers: dealBreakers ?? this.dealBreakers,
      futureGoals: futureGoals == _rpSentinel
          ? this.futureGoals
          : futureGoals as String?,
    );
  }
}

const _rpSentinel = Object();

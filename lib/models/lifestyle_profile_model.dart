/// Lifestyle profile — daily habits and lifestyle preferences.
class LifestyleProfile {
  final String userId;
  final String? routineType;
  final String? fitnessFrequency;
  final List<String> foodPreferences;
  final String? petPreference;
  final String? travelFrequency;
  final String? socializingFrequency;
  final String? weekendLifestyle;
  final String? smokingPreference;
  final String? alcoholPreference;
  final String? workLifeBalance;

  const LifestyleProfile({
    required this.userId,
    this.routineType,
    this.fitnessFrequency,
    this.foodPreferences = const [],
    this.petPreference,
    this.travelFrequency,
    this.socializingFrequency,
    this.weekendLifestyle,
    this.smokingPreference,
    this.alcoholPreference,
    this.workLifeBalance,
  });

  factory LifestyleProfile.fromJson(Map<String, dynamic> json) {
    return LifestyleProfile(
      userId: json['user_id'] as String,
      routineType: json['routine_type'] as String?,
      fitnessFrequency: json['fitness_frequency'] as String?,
      foodPreferences:
          (json['food_preferences'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      petPreference: json['pet_preference'] as String?,
      travelFrequency: json['travel_frequency'] as String?,
      socializingFrequency: json['socializing_frequency'] as String?,
      weekendLifestyle: json['weekend_lifestyle'] as String?,
      smokingPreference: json['smoking_preference'] as String?,
      alcoholPreference: json['alcohol_preference'] as String?,
      workLifeBalance: json['work_life_balance'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'routine_type': routineType,
    'fitness_frequency': fitnessFrequency,
    'food_preferences': foodPreferences,
    'pet_preference': petPreference,
    'travel_frequency': travelFrequency,
    'socializing_frequency': socializingFrequency,
    'weekend_lifestyle': weekendLifestyle,
    'smoking_preference': smokingPreference,
    'alcohol_preference': alcoholPreference,
    'work_life_balance': workLifeBalance,
  };

  LifestyleProfile copyWith({
    String? userId,
    Object? routineType = _lpSentinel,
    Object? fitnessFrequency = _lpSentinel,
    List<String>? foodPreferences,
    Object? petPreference = _lpSentinel,
    Object? travelFrequency = _lpSentinel,
    Object? socializingFrequency = _lpSentinel,
    Object? weekendLifestyle = _lpSentinel,
    Object? smokingPreference = _lpSentinel,
    Object? alcoholPreference = _lpSentinel,
    Object? workLifeBalance = _lpSentinel,
  }) {
    return LifestyleProfile(
      userId: userId ?? this.userId,
      routineType: routineType == _lpSentinel
          ? this.routineType
          : routineType as String?,
      fitnessFrequency: fitnessFrequency == _lpSentinel
          ? this.fitnessFrequency
          : fitnessFrequency as String?,
      foodPreferences: foodPreferences ?? this.foodPreferences,
      petPreference: petPreference == _lpSentinel
          ? this.petPreference
          : petPreference as String?,
      travelFrequency: travelFrequency == _lpSentinel
          ? this.travelFrequency
          : travelFrequency as String?,
      socializingFrequency: socializingFrequency == _lpSentinel
          ? this.socializingFrequency
          : socializingFrequency as String?,
      weekendLifestyle: weekendLifestyle == _lpSentinel
          ? this.weekendLifestyle
          : weekendLifestyle as String?,
      smokingPreference: smokingPreference == _lpSentinel
          ? this.smokingPreference
          : smokingPreference as String?,
      alcoholPreference: alcoholPreference == _lpSentinel
          ? this.alcoholPreference
          : alcoholPreference as String?,
      workLifeBalance: workLifeBalance == _lpSentinel
          ? this.workLifeBalance
          : workLifeBalance as String?,
    );
  }
}

const _lpSentinel = Object();

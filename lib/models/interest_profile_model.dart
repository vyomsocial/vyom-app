/// Interest profile — user's interests, hobbies and custom tags.
class InterestProfile {
  final String userId;
  final List<String> interests;
  final List<String> hobbies;
  final List<String> favouriteInterests;
  final List<String> customInterests;

  const InterestProfile({
    required this.userId,
    this.interests = const [],
    this.hobbies = const [],
    this.favouriteInterests = const [],
    this.customInterests = const [],
  });

  factory InterestProfile.fromJson(Map<String, dynamic> json) {
    return InterestProfile(
      userId: json['user_id'] as String,
      interests:
          (json['interests'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      hobbies:
          (json['hobbies'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      favouriteInterests:
          (json['favourite_interests'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      customInterests:
          (json['custom_interests'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'interests': interests,
    'hobbies': hobbies,
    'favourite_interests': favouriteInterests,
    'custom_interests': customInterests,
  };

  InterestProfile copyWith({
    String? userId,
    List<String>? interests,
    List<String>? hobbies,
    List<String>? favouriteInterests,
    List<String>? customInterests,
  }) {
    return InterestProfile(
      userId: userId ?? this.userId,
      interests: interests ?? this.interests,
      hobbies: hobbies ?? this.hobbies,
      favouriteInterests: favouriteInterests ?? this.favouriteInterests,
      customInterests: customInterests ?? this.customInterests,
    );
  }
}

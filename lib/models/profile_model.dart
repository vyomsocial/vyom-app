/// Profile Data Model for Discover, Profiles & Compatibility
class ProfileModel {
  final String id;
  final String name;
  final String? username;
  final int age;
  final String profession;
  final String location;
  final String imageUrl;
  final String? gender;
  final bool hasKnownAge;
  final double compatibilityMatch;
  final double distanceMiles;
  final bool hasKnownDistance;
  final bool isVerified;
  final bool isOfficial;
  final bool isPremium;
  final List<String> tags;
  final String whyYouMatch;
  final String bio;
  final String zodiac;
  final double emotionalResonance;
  final String? archetype;
  final String? attachmentStyle;
  final List<String> loveLanguages;
  final double? personalityAlignment;
  final bool hasPersonalizedMatch;
  final int? followersCount;
  final int? followingCount;
  final DateTime? createdAt;

  String get occupation => profession;
  List<String> get passions => tags;
  bool get hasGoldBadge => isOfficial || isPremium;
  bool get hasVerifiedBadge => isVerified || isOfficial;

  const ProfileModel({
    required this.id,
    required this.name,
    this.username,
    required this.age,
    required this.profession,
    required this.location,
    required this.imageUrl,
    this.gender,
    this.hasKnownAge = true,
    required this.compatibilityMatch,
    required this.distanceMiles,
    this.hasKnownDistance = false,
    this.isVerified = false,
    this.isOfficial = false,
    this.isPremium = false,
    required this.tags,
    required this.whyYouMatch,
    required this.bio,
    required this.zodiac,
    required this.emotionalResonance,
    this.archetype,
    this.attachmentStyle,
    this.loveLanguages = const [],
    this.personalityAlignment,
    this.hasPersonalizedMatch = false,
    this.followersCount,
    this.followingCount,
    this.createdAt,
  });

  ProfileModel copyWith({
    double? compatibilityMatch,
    String? whyYouMatch,
    double? personalityAlignment,
    bool? hasPersonalizedMatch,
    bool clearPersonalityAlignment = false,
    double? distanceMiles,
    bool? hasKnownDistance,
  }) {
    return ProfileModel(
      id: id,
      name: name,
      username: username,
      age: age,
      profession: profession,
      location: location,
      imageUrl: imageUrl,
      gender: gender,
      hasKnownAge: hasKnownAge,
      compatibilityMatch: compatibilityMatch ?? this.compatibilityMatch,
      distanceMiles: distanceMiles ?? this.distanceMiles,
      hasKnownDistance: hasKnownDistance ?? this.hasKnownDistance,
      isVerified: isVerified,
      isOfficial: isOfficial,
      isPremium: isPremium,
      tags: tags,
      whyYouMatch: whyYouMatch ?? this.whyYouMatch,
      bio: bio,
      zodiac: zodiac,
      emotionalResonance: emotionalResonance,
      archetype: archetype,
      attachmentStyle: attachmentStyle,
      loveLanguages: loveLanguages,
      personalityAlignment:
          personalityAlignment ??
          (clearPersonalityAlignment ? null : this.personalityAlignment),
      hasPersonalizedMatch: hasPersonalizedMatch ?? this.hasPersonalizedMatch,
      followersCount: followersCount,
      followingCount: followingCount,
      createdAt: createdAt,
    );
  }
}

class SwipeProfile {
  const SwipeProfile({
    required this.id,
    required this.name,
    this.username,
    this.photoUrl,
    this.age,
    this.gender,
    this.bio,
    this.city,
    this.profession,
    this.distanceKm,
    this.interests = const [],
    this.personality = const {},
    this.relationshipIntention,
  });

  final String id;
  final String name;
  final String? username;
  final String? photoUrl;
  final int? age;
  final String? gender;
  final String? bio;
  final String? city;
  final String? profession;
  final int? distanceKm;
  final List<String> interests;
  final Map<String, dynamic> personality;
  final String? relationshipIntention;

  factory SwipeProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    final name = json['name']?.toString().trim() ?? '';
    if (id.isEmpty || name.isEmpty) {
      throw const FormatException(
        'Swipe profile is missing its public ID or name.',
      );
    }

    return SwipeProfile(
      id: id,
      name: name,
      username: _optionalString(json['username']),
      photoUrl: _optionalString(json['photo_url']),
      age: (json['age'] as num?)?.toInt(),
      gender: _optionalString(json['gender']),
      bio: _optionalString(json['bio']),
      city: _optionalString(json['city']),
      profession: _optionalString(json['profession']),
      distanceKm: (json['distance_km'] as num?)?.toInt(),
      interests: (json['interests'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      personality: json['personality'] is Map
          ? Map<String, dynamic>.from(json['personality'] as Map)
          : const {},
      relationshipIntention: _optionalString(json['relationship_intention']),
    );
  }

  static String? _optionalString(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }
}

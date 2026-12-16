/// Physical profile — optional appearance details.
class PhysicalProfile {
  final String userId;
  final String? heightCm;
  final String? hairColor;
  final String? eyeColor;
  final List<String> fashionStyles;
  final List<String> fitnessInterests;
  final List<String> appearanceTags;

  const PhysicalProfile({
    required this.userId,
    this.heightCm,
    this.hairColor,
    this.eyeColor,
    this.fashionStyles = const [],
    this.fitnessInterests = const [],
    this.appearanceTags = const [],
  });

  factory PhysicalProfile.fromJson(Map<String, dynamic> json) {
    return PhysicalProfile(
      userId: json['user_id'] as String,
      heightCm: json['height_cm'] as String?,
      hairColor: json['hair_color'] as String?,
      eyeColor: json['eye_color'] as String?,
      fashionStyles:
          (json['fashion_styles'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      fitnessInterests:
          (json['fitness_interests'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
      appearanceTags:
          (json['appearance_tags'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'height_cm': heightCm,
    'hair_color': hairColor,
    'eye_color': eyeColor,
    'fashion_styles': fashionStyles,
    'fitness_interests': fitnessInterests,
    'appearance_tags': appearanceTags,
  };

  PhysicalProfile copyWith({
    String? userId,
    Object? heightCm = _phpSentinel,
    Object? hairColor = _phpSentinel,
    Object? eyeColor = _phpSentinel,
    List<String>? fashionStyles,
    List<String>? fitnessInterests,
    List<String>? appearanceTags,
  }) {
    return PhysicalProfile(
      userId: userId ?? this.userId,
      heightCm: heightCm == _phpSentinel ? this.heightCm : heightCm as String?,
      hairColor: hairColor == _phpSentinel
          ? this.hairColor
          : hairColor as String?,
      eyeColor: eyeColor == _phpSentinel ? this.eyeColor : eyeColor as String?,
      fashionStyles: fashionStyles ?? this.fashionStyles,
      fitnessInterests: fitnessInterests ?? this.fitnessInterests,
      appearanceTags: appearanceTags ?? this.appearanceTags,
    );
  }
}

const _phpSentinel = Object();

/// Profile visibility and privacy settings.
class ProfileVisibility {
  final String userId;

  /// 'public', 'connections', or 'private'
  final String profileVisibility;
  final String photoVisibility;

  /// Server-calculated access for the current viewer; this is not persisted.
  final bool? canViewPhotos;
  final bool ageVisible;

  /// 'everyone', 'connections', 'nobody'
  final String genderVisible;
  final String pronounsVisible;
  final String interestsVisible;
  final String lifestyleVisible;
  final bool onlineStatus;
  final bool approximateDistance;

  /// 'everyone', 'connections', 'nobody'
  final String discoverability;

  /// 'everyone', 'connections', 'nobody'
  final String messagePermissions;
  final bool bioVisible;
  final bool locationVisible;
  final bool educationVisible;
  final bool professionVisible;
  final bool languagesVisible;
  final String followListsVisible;
  final String highlightsVisible;
  final String compatibilityVisible;

  const ProfileVisibility({
    required this.userId,
    this.profileVisibility = 'connections',
    this.photoVisibility = 'connections',
    this.canViewPhotos,
    this.ageVisible = true,
    this.genderVisible = 'everyone',
    this.pronounsVisible = 'connections',
    this.interestsVisible = 'everyone',
    this.lifestyleVisible = 'connections',
    this.onlineStatus = true,
    this.approximateDistance = true,
    this.discoverability = 'everyone',
    this.messagePermissions = 'connections',
    this.bioVisible = true,
    this.locationVisible = true,
    this.educationVisible = true,
    this.professionVisible = true,
    this.languagesVisible = true,
    this.followListsVisible = 'everyone',
    this.highlightsVisible = 'everyone',
    this.compatibilityVisible = 'everyone',
  });

  factory ProfileVisibility.fromJson(Map<String, dynamic> json) {
    return ProfileVisibility(
      userId: json['user_id'] as String,
      profileVisibility: json['profile_visibility'] as String? ?? 'connections',
      photoVisibility: json['photo_visibility'] as String? ?? 'connections',
      canViewPhotos: json['can_view_photos'] as bool?,
      ageVisible: json['age_visible'] as bool? ?? true,
      genderVisible: json['gender_visible'] as String? ?? 'everyone',
      pronounsVisible: json['pronouns_visible'] as String? ?? 'connections',
      interestsVisible: json['interests_visible'] as String? ?? 'everyone',
      lifestyleVisible: json['lifestyle_visible'] as String? ?? 'connections',
      onlineStatus: json['online_status'] as bool? ?? true,
      approximateDistance: json['approximate_distance'] as bool? ?? true,
      discoverability: json['discoverability'] as String? ?? 'everyone',
      messagePermissions:
          json['message_permissions'] as String? ?? 'connections',
      bioVisible: json['bio_visible'] as bool? ?? true,
      locationVisible: json['location_visible'] as bool? ?? true,
      educationVisible: json['education_visible'] as bool? ?? true,
      professionVisible: json['profession_visible'] as bool? ?? true,
      languagesVisible: json['languages_visible'] as bool? ?? true,
      followListsVisible: json['follow_lists_visible'] as String? ?? 'everyone',
      highlightsVisible: json['highlights_visible'] as String? ?? 'everyone',
      compatibilityVisible:
          json['compatibility_visible'] as String? ?? 'everyone',
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': userId,
    'profile_visibility': profileVisibility,
    'photo_visibility': photoVisibility,
    'age_visible': ageVisible,
    'gender_visible': genderVisible,
    'pronouns_visible': pronounsVisible,
    'interests_visible': interestsVisible,
    'lifestyle_visible': lifestyleVisible,
    'online_status': onlineStatus,
    'approximate_distance': approximateDistance,
    'discoverability': discoverability,
    'message_permissions': messagePermissions,
    'bio_visible': bioVisible,
    'location_visible': locationVisible,
    'education_visible': educationVisible,
    'profession_visible': professionVisible,
    'languages_visible': languagesVisible,
    'follow_lists_visible': followListsVisible,
    'highlights_visible': highlightsVisible,
    'compatibility_visible': compatibilityVisible,
  };

  ProfileVisibility copyWith({
    String? userId,
    String? profileVisibility,
    String? photoVisibility,
    bool? canViewPhotos,
    bool? ageVisible,
    String? genderVisible,
    String? pronounsVisible,
    String? interestsVisible,
    String? lifestyleVisible,
    bool? onlineStatus,
    bool? approximateDistance,
    String? discoverability,
    String? messagePermissions,
    bool? bioVisible,
    bool? locationVisible,
    bool? educationVisible,
    bool? professionVisible,
    bool? languagesVisible,
    String? followListsVisible,
    String? highlightsVisible,
    String? compatibilityVisible,
  }) {
    return ProfileVisibility(
      userId: userId ?? this.userId,
      profileVisibility: profileVisibility ?? this.profileVisibility,
      photoVisibility: photoVisibility ?? this.photoVisibility,
      canViewPhotos: canViewPhotos ?? this.canViewPhotos,
      ageVisible: ageVisible ?? this.ageVisible,
      genderVisible: genderVisible ?? this.genderVisible,
      pronounsVisible: pronounsVisible ?? this.pronounsVisible,
      interestsVisible: interestsVisible ?? this.interestsVisible,
      lifestyleVisible: lifestyleVisible ?? this.lifestyleVisible,
      onlineStatus: onlineStatus ?? this.onlineStatus,
      approximateDistance: approximateDistance ?? this.approximateDistance,
      discoverability: discoverability ?? this.discoverability,
      messagePermissions: messagePermissions ?? this.messagePermissions,
      bioVisible: bioVisible ?? this.bioVisible,
      locationVisible: locationVisible ?? this.locationVisible,
      educationVisible: educationVisible ?? this.educationVisible,
      professionVisible: professionVisible ?? this.professionVisible,
      languagesVisible: languagesVisible ?? this.languagesVisible,
      followListsVisible: followListsVisible ?? this.followListsVisible,
      highlightsVisible: highlightsVisible ?? this.highlightsVisible,
      compatibilityVisible: compatibilityVisible ?? this.compatibilityVisible,
    );
  }
}

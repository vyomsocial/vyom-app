import 'consent_record_model.dart';
import 'interest_profile_model.dart';
import 'lifestyle_profile_model.dart';
import 'personality_profile_model.dart';
import 'physical_profile_model.dart';
import 'profile_media_model.dart';
import 'profile_prompt_model.dart';
import 'profile_visibility_model.dart';
import 'relationship_preferences_model.dart';
import 'social_preferences_model.dart';
import 'user_profile_model.dart';

/// Aggregate that holds all profile sub-documents for a single user.
class CompleteUserProfile {
  final UserProfile? userProfile;
  final PersonalityProfile? personalityProfile;
  final InterestProfile? interestProfile;
  final LifestyleProfile? lifestyleProfile;
  final RelationshipPreferences? relationshipPreferences;
  final SocialPreferences? socialPreferences;
  final PhysicalProfile? physicalProfile;
  final List<ProfileMedia> media;
  final List<ProfilePrompt> prompts;
  final ProfileVisibility? visibility;
  final List<ConsentRecord> consentRecords;

  const CompleteUserProfile({
    this.userProfile,
    this.personalityProfile,
    this.interestProfile,
    this.lifestyleProfile,
    this.relationshipPreferences,
    this.socialPreferences,
    this.physicalProfile,
    this.media = const [],
    this.prompts = const [],
    this.visibility,
    this.consentRecords = const [],
  });

  factory CompleteUserProfile.fromVisibleJson(Map<String, dynamic> json) {
    Map<String, dynamic>? object(String key) {
      final value = json[key];
      return value is Map ? Map<String, dynamic>.from(value) : null;
    }

    List<T> list<T>(String key, T Function(Map<String, dynamic>) fromJson) {
      final value = json[key];
      if (value is! List) return const [];
      return value
          .whereType<Map>()
          .map((row) => fromJson(Map<String, dynamic>.from(row)))
          .toList();
    }

    final userProfile = object('user_profile');
    final personalityProfile = object('personality_profile');
    final interestProfile = object('interest_profile');
    final lifestyleProfile = object('lifestyle_profile');
    final relationshipPreferences = object('relationship_preferences');
    final socialPreferences = object('social_preferences');
    final physicalProfile = object('physical_profile');
    final visibility = object('visibility');

    if (userProfile != null) {
      userProfile
        ..remove('date_of_birth_private')
        ..remove('instagram_id');
    }
    if (relationshipPreferences != null) {
      relationshipPreferences
        ..remove('preferred_age_min')
        ..remove('preferred_age_max')
        ..remove('preferred_distance_km')
        ..remove('preferred_genders')
        ..remove('deal_breakers');
    }

    return CompleteUserProfile(
      userProfile: userProfile == null
          ? null
          : UserProfile.fromJson(userProfile),
      personalityProfile: personalityProfile == null
          ? null
          : PersonalityProfile.fromJson(personalityProfile),
      interestProfile: interestProfile == null
          ? null
          : InterestProfile.fromJson(interestProfile),
      lifestyleProfile: lifestyleProfile == null
          ? null
          : LifestyleProfile.fromJson(lifestyleProfile),
      relationshipPreferences: relationshipPreferences == null
          ? null
          : RelationshipPreferences.fromJson(relationshipPreferences),
      socialPreferences: socialPreferences == null
          ? null
          : SocialPreferences.fromJson(socialPreferences),
      physicalProfile: physicalProfile == null
          ? null
          : PhysicalProfile.fromJson(physicalProfile),
      prompts: list('prompts', ProfilePrompt.fromJson),
      visibility: visibility == null
          ? null
          : ProfileVisibility.fromJson(visibility),
    );
  }

  /// Returns a 0–100 percentage of meaningful non-sensitive fields filled.
  ///
  /// Scoring (11 total points):
  ///  - userProfile.displayName  (1)
  ///  - userProfile.gender       (1)
  ///  - userProfile.city         (1)
  ///  - userProfile.education    (1)
  ///  - userProfile.profession   (1)
  ///  - userProfile.headline     (1)
  ///  - userProfile.bio          (1)
  ///  - interestProfile has ≥ 3 interests (1)
  ///  - personalityProfile.energyType set (1)
  ///  - at least 1 photo in media (1)
  ///  - at least 2 prompts answered (1)
  double get completionPercentage {
    const int total = 11;
    int filled = 0;

    if (userProfile != null) {
      if (userProfile!.displayName?.isNotEmpty == true) filled++;
      if (userProfile!.gender?.isNotEmpty == true) filled++;
      if (userProfile!.city?.isNotEmpty == true) filled++;
      if (userProfile!.education?.isNotEmpty == true) filled++;
      if (userProfile!.profession?.isNotEmpty == true) filled++;
      if (userProfile!.headline?.isNotEmpty == true) filled++;
      if (userProfile!.bio?.isNotEmpty == true) filled++;
    }

    if ((interestProfile?.interests.length ?? 0) >= 3) filled++;
    if (personalityProfile?.energyType?.isNotEmpty == true) filled++;
    if (media.isNotEmpty) filled++;
    if (prompts.length >= 2) filled++;

    return (filled / total) * 100;
  }

  CompleteUserProfile copyWith({
    UserProfile? userProfile,
    PersonalityProfile? personalityProfile,
    InterestProfile? interestProfile,
    LifestyleProfile? lifestyleProfile,
    RelationshipPreferences? relationshipPreferences,
    SocialPreferences? socialPreferences,
    PhysicalProfile? physicalProfile,
    List<ProfileMedia>? media,
    List<ProfilePrompt>? prompts,
    ProfileVisibility? visibility,
    List<ConsentRecord>? consentRecords,
  }) {
    return CompleteUserProfile(
      userProfile: userProfile ?? this.userProfile,
      personalityProfile: personalityProfile ?? this.personalityProfile,
      interestProfile: interestProfile ?? this.interestProfile,
      lifestyleProfile: lifestyleProfile ?? this.lifestyleProfile,
      relationshipPreferences:
          relationshipPreferences ?? this.relationshipPreferences,
      socialPreferences: socialPreferences ?? this.socialPreferences,
      physicalProfile: physicalProfile ?? this.physicalProfile,
      media: media ?? this.media,
      prompts: prompts ?? this.prompts,
      visibility: visibility ?? this.visibility,
      consentRecords: consentRecords ?? this.consentRecords,
    );
  }
}

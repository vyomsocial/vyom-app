import '../models/complete_user_profile_model.dart';
import '../models/consent_record_model.dart';
import '../models/interest_profile_model.dart';
import '../models/lifestyle_profile_model.dart';
import '../models/onboarding_progress_model.dart';
import '../models/personality_profile_model.dart';
import '../models/physical_profile_model.dart';
import '../models/profile_media_model.dart';
import '../models/profile_prompt_model.dart';
import '../models/profile_visibility_model.dart';
import '../models/relationship_preferences_model.dart';
import '../models/social_preferences_model.dart';
import '../models/user_profile_model.dart';

/// Abstract repository contract for all profile data operations.
/// Both Supabase and local implementations must satisfy this interface.
abstract class ProfileRepository {
  // ── Onboarding Progress ──────────────────────────────────────────────────

  Future<OnboardingProgress?> getOnboardingProgress(String userId);
  Future<bool> saveOnboardingProgress(OnboardingProgress progress);

  // ── User Profile ─────────────────────────────────────────────────────────

  Future<UserProfile?> getUserProfile(String userId);
  Future<bool> saveUserProfile(UserProfile profile);

  // ── Personality Profile ───────────────────────────────────────────────────

  Future<PersonalityProfile?> getPersonalityProfile(String userId);
  Future<bool> savePersonalityProfile(PersonalityProfile profile);

  // ── Interest Profile ──────────────────────────────────────────────────────

  Future<InterestProfile?> getInterestProfile(String userId);
  Future<bool> saveInterestProfile(InterestProfile profile);

  // ── Lifestyle Profile ─────────────────────────────────────────────────────

  Future<LifestyleProfile?> getLifestyleProfile(String userId);
  Future<bool> saveLifestyleProfile(LifestyleProfile profile);

  // ── Relationship Preferences ──────────────────────────────────────────────

  Future<RelationshipPreferences?> getRelationshipPreferences(String userId);
  Future<bool> saveRelationshipPreferences(RelationshipPreferences prefs);

  // ── Social Preferences ────────────────────────────────────────────────────

  Future<SocialPreferences?> getSocialPreferences(String userId);
  Future<bool> saveSocialPreferences(SocialPreferences prefs);

  // ── Physical Profile ──────────────────────────────────────────────────────

  Future<PhysicalProfile?> getPhysicalProfile(String userId);
  Future<bool> savePhysicalProfile(PhysicalProfile profile);

  // ── Profile Media ─────────────────────────────────────────────────────────

  Future<List<ProfileMedia>> getProfileMedia(String userId);
  Future<bool> saveProfileMedia(ProfileMedia media);
  Future<bool> deleteProfileMedia(String mediaId);
  Future<bool> reorderMedia(String userId, List<String> orderedIds);

  // ── Profile Prompts ───────────────────────────────────────────────────────

  Future<List<ProfilePrompt>> getProfilePrompts(String userId);
  Future<bool> saveProfilePrompt(ProfilePrompt prompt);
  Future<bool> deleteProfilePrompt(String promptId);

  // ── Profile Visibility ────────────────────────────────────────────────────

  Future<ProfileVisibility?> getProfileVisibility(String userId);
  Future<bool> saveProfileVisibility(ProfileVisibility visibility);

  // ── Consent Records ───────────────────────────────────────────────────────

  Future<List<ConsentRecord>> getConsentRecords(String userId);
  Future<bool> saveConsentRecord(ConsentRecord record);

  // ── Aggregate ─────────────────────────────────────────────────────────────

  Future<CompleteUserProfile> getCompleteProfile(String userId);

  // ── Submission ────────────────────────────────────────────────────────────

  /// Mark the profile as fully submitted / completed onboarding.
  Future<bool> submitProfile(String userId);
}

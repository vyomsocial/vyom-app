import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
import 'profile_repository.dart';

/// Supabase-backed implementation of [ProfileRepository].
///
/// Table names:
///   user_profiles, personality_profiles, interest_profiles,
///   lifestyle_profiles, relationship_preferences, social_preferences,
///   physical_profiles, profile_media, profile_prompts,
///   profile_visibility, onboarding_progress, consent_records
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository();

  SupabaseClient get _client => Supabase.instance.client;

  // ── Helpers ───────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _fetchSingle(
    String table,
    String userId,
  ) async {
    try {
      final data = await _client
          .from(table)
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      return data;
    } catch (e) {
      debugPrint('[$table] fetchSingle error: $e');
      return null;
    }
  }

  Future<bool> _upsert(String table, Map<String, dynamic> data) async {
    try {
      await _client.from(table).upsert(data);
      return true;
    } catch (e) {
      debugPrint('[$table] upsert error: $e');
      return false;
    }
  }

  // ── Onboarding Progress ───────────────────────────────────────────────────

  @override
  Future<OnboardingProgress?> getOnboardingProgress(String userId) async {
    final data = await _fetchSingle('onboarding_progress', userId);
    return data != null ? OnboardingProgress.fromJson(data) : null;
  }

  @override
  Future<bool> saveOnboardingProgress(OnboardingProgress progress) =>
      _upsert('onboarding_progress', progress.toJson());

  // ── User Profile ──────────────────────────────────────────────────────────

  @override
  Future<UserProfile?> getUserProfile(String userId) async {
    final data = await _fetchSingle('user_profiles', userId);
    return data != null ? UserProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveUserProfile(UserProfile profile) async {
    final payload = Map<String, dynamic>.from(profile.toJsonPrivate());
    final dob = profile.dateOfBirthPrivate;
    if (dob != null) {
      payload['date_of_birth_private'] = DateTime.utc(
        dob.year,
        dob.month,
        dob.day,
      ).toIso8601String();
    } else {
      payload.remove('date_of_birth_private');
    }

    try {
      final existing = await _client
          .from('user_profiles')
          .select('date_of_birth_private')
          .eq('user_id', profile.userId)
          .maybeSingle();
      // DOB is locked by vyom_guard_private_dob_v1 trigger once set;
      // omit it on subsequent profile updates so name/gender/bio saves succeed.
      if (existing != null && existing['date_of_birth_private'] != null) {
        payload.remove('date_of_birth_private');
        await _client
            .from('user_profiles')
            .update(payload)
            .eq('user_id', profile.userId);
        return true;
      }
    } catch (e) {
      debugPrint('[user_profiles] pre-check error: $e');
    }

    return _upsert('user_profiles', payload);
  }

  // ── Personality Profile ───────────────────────────────────────────────────

  @override
  Future<PersonalityProfile?> getPersonalityProfile(String userId) async {
    final data = await _fetchSingle('personality_profiles', userId);
    return data != null ? PersonalityProfile.fromJson(data) : null;
  }

  @override
  Future<bool> savePersonalityProfile(PersonalityProfile profile) =>
      _upsert('personality_profiles', profile.toJson());

  // ── Interest Profile ──────────────────────────────────────────────────────

  @override
  Future<InterestProfile?> getInterestProfile(String userId) async {
    final data = await _fetchSingle('interest_profiles', userId);
    return data != null ? InterestProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveInterestProfile(InterestProfile profile) =>
      _upsert('interest_profiles', profile.toJson());

  // ── Lifestyle Profile ─────────────────────────────────────────────────────

  @override
  Future<LifestyleProfile?> getLifestyleProfile(String userId) async {
    final data = await _fetchSingle('lifestyle_profiles', userId);
    return data != null ? LifestyleProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveLifestyleProfile(LifestyleProfile profile) =>
      _upsert('lifestyle_profiles', profile.toJson());

  // ── Relationship Preferences ──────────────────────────────────────────────

  @override
  Future<RelationshipPreferences?> getRelationshipPreferences(
    String userId,
  ) async {
    final data = await _fetchSingle('relationship_preferences', userId);
    return data != null ? RelationshipPreferences.fromJson(data) : null;
  }

  @override
  Future<bool> saveRelationshipPreferences(RelationshipPreferences prefs) =>
      _upsert('relationship_preferences', prefs.toJson());

  // ── Social Preferences ────────────────────────────────────────────────────

  @override
  Future<SocialPreferences?> getSocialPreferences(String userId) async {
    final data = await _fetchSingle('social_preferences', userId);
    return data != null ? SocialPreferences.fromJson(data) : null;
  }

  @override
  Future<bool> saveSocialPreferences(SocialPreferences prefs) =>
      _upsert('social_preferences', prefs.toJson());

  // ── Physical Profile ──────────────────────────────────────────────────────

  @override
  Future<PhysicalProfile?> getPhysicalProfile(String userId) async {
    final data = await _fetchSingle('physical_profiles', userId);
    return data != null ? PhysicalProfile.fromJson(data) : null;
  }

  @override
  Future<bool> savePhysicalProfile(PhysicalProfile profile) =>
      _upsert('physical_profiles', profile.toJson());

  // ── Profile Media ─────────────────────────────────────────────────────────

  @override
  Future<List<ProfileMedia>> getProfileMedia(String userId) async {
    try {
      final data = await _client
          .from('profile_media')
          .select()
          .eq('user_id', userId)
          .order('sort_order');
      return (data as List<dynamic>)
          .map((e) => ProfileMedia.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[profile_media] getProfileMedia error: $e');
      return [];
    }
  }

  @override
  Future<bool> saveProfileMedia(ProfileMedia media) =>
      _upsert('profile_media', media.toJson());

  @override
  Future<bool> deleteProfileMedia(String mediaId) async {
    try {
      await _client.from('profile_media').delete().eq('id', mediaId);
      return true;
    } catch (e) {
      debugPrint('[profile_media] deleteProfileMedia error: $e');
      return false;
    }
  }

  @override
  Future<bool> reorderMedia(String userId, List<String> orderedIds) async {
    try {
      for (int i = 0; i < orderedIds.length; i++) {
        await _client
            .from('profile_media')
            .update({'sort_order': i})
            .eq('id', orderedIds[i])
            .eq('user_id', userId);
      }
      return true;
    } catch (e) {
      debugPrint('[profile_media] reorderMedia error: $e');
      return false;
    }
  }

  // ── Profile Prompts ───────────────────────────────────────────────────────

  @override
  Future<List<ProfilePrompt>> getProfilePrompts(String userId) async {
    try {
      final data = await _client
          .from('profile_prompts')
          .select()
          .eq('user_id', userId);
      return (data as List<dynamic>)
          .map((e) => ProfilePrompt.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[profile_prompts] getProfilePrompts error: $e');
      return [];
    }
  }

  @override
  Future<bool> saveProfilePrompt(ProfilePrompt prompt) =>
      _upsert('profile_prompts', prompt.toJson());

  @override
  Future<bool> deleteProfilePrompt(String promptId) async {
    try {
      await _client.from('profile_prompts').delete().eq('id', promptId);
      return true;
    } catch (e) {
      debugPrint('[profile_prompts] deleteProfilePrompt error: $e');
      return false;
    }
  }

  // ── Profile Visibility ────────────────────────────────────────────────────

  @override
  Future<ProfileVisibility?> getProfileVisibility(String userId) async {
    final data = await _fetchSingle('profile_visibility', userId);
    return data != null ? ProfileVisibility.fromJson(data) : null;
  }

  @override
  Future<bool> saveProfileVisibility(ProfileVisibility visibility) =>
      _upsert('profile_visibility', visibility.toJson());

  // ── Consent Records ───────────────────────────────────────────────────────

  @override
  Future<List<ConsentRecord>> getConsentRecords(String userId) async {
    try {
      final data = await _client
          .from('consent_records')
          .select()
          .eq('user_id', userId);
      return (data as List<dynamic>)
          .map((e) => ConsentRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('[consent_records] getConsentRecords error: $e');
      return [];
    }
  }

  @override
  Future<bool> saveConsentRecord(ConsentRecord record) =>
      _upsert('consent_records', record.toJson());

  // ── Aggregate ─────────────────────────────────────────────────────────────

  @override
  Future<CompleteUserProfile> getCompleteProfile(String userId) async {
    final results = await Future.wait([
      getUserProfile(userId),
      getPersonalityProfile(userId),
      getInterestProfile(userId),
      getLifestyleProfile(userId),
      getRelationshipPreferences(userId),
      getSocialPreferences(userId),
      getPhysicalProfile(userId),
      getProfileMedia(userId),
      getProfilePrompts(userId),
      getProfileVisibility(userId),
      getConsentRecords(userId),
    ]);

    return CompleteUserProfile(
      userProfile: results[0] as UserProfile?,
      personalityProfile: results[1] as PersonalityProfile?,
      interestProfile: results[2] as InterestProfile?,
      lifestyleProfile: results[3] as LifestyleProfile?,
      relationshipPreferences: results[4] as RelationshipPreferences?,
      socialPreferences: results[5] as SocialPreferences?,
      physicalProfile: results[6] as PhysicalProfile?,
      media: results[7] as List<ProfileMedia>,
      prompts: results[8] as List<ProfilePrompt>,
      visibility: results[9] as ProfileVisibility?,
      consentRecords: results[10] as List<ConsentRecord>,
    );
  }

  // ── Submission ────────────────────────────────────────────────────────────

  @override
  Future<bool> submitProfile(String userId) async {
    try {
      await _client.from('onboarding_progress').upsert({
        'user_id': userId,
        'current_step': 17,
        'completed_steps': List.generate(17, (i) => i + 1),
        'completion_status': 'completed',
        'last_saved_at': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      debugPrint('[onboarding_progress] submitProfile error: $e');
      return false;
    }
  }
}

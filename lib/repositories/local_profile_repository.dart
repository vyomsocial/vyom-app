/// LOCAL STORAGE ONLY — Not synced to remote. Use for development/offline.
///
/// Key format: 'vyom_{entityType}_{userId}'
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class LocalProfileRepository implements ProfileRepository {
  LocalProfileRepository();

  // ── Key helpers ───────────────────────────────────────────────────────────

  String _key(String entity, String userId) => 'vyom_${entity}_$userId';
  String _listKey(String entity, String userId) =>
      'vyom_${entity}_list_$userId';

  // ── Generic helpers ───────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _load(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return null;
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[LocalRepo] load($key) error: $e');
      return null;
    }
  }

  Future<bool> _save(String key, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(key, jsonEncode(data));
    } catch (e) {
      debugPrint('[LocalRepo] save($key) error: $e');
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> _loadList(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List<dynamic>)
          .map((e) => e as Map<String, dynamic>)
          .toList();
    } catch (e) {
      debugPrint('[LocalRepo] loadList($key) error: $e');
      return [];
    }
  }

  Future<bool> _saveList(String key, List<Map<String, dynamic>> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return await prefs.setString(key, jsonEncode(list));
    } catch (e) {
      debugPrint('[LocalRepo] saveList($key) error: $e');
      return false;
    }
  }

  // ── Onboarding Progress ───────────────────────────────────────────────────

  @override
  Future<OnboardingProgress?> getOnboardingProgress(String userId) async {
    final data = await _load(_key('onboarding', userId));
    return data != null ? OnboardingProgress.fromJson(data) : null;
  }

  @override
  Future<bool> saveOnboardingProgress(OnboardingProgress progress) =>
      _save(_key('onboarding', progress.userId), progress.toJson());

  // ── User Profile ──────────────────────────────────────────────────────────

  @override
  Future<UserProfile?> getUserProfile(String userId) async {
    final data = await _load(_key('user_profile', userId));
    return data != null ? UserProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveUserProfile(UserProfile profile) =>
      _save(_key('user_profile', profile.userId), profile.toJsonPrivate());

  // ── Personality Profile ───────────────────────────────────────────────────

  @override
  Future<PersonalityProfile?> getPersonalityProfile(String userId) async {
    final data = await _load(_key('personality', userId));
    return data != null ? PersonalityProfile.fromJson(data) : null;
  }

  @override
  Future<bool> savePersonalityProfile(PersonalityProfile profile) =>
      _save(_key('personality', profile.userId), profile.toJson());

  // ── Interest Profile ──────────────────────────────────────────────────────

  @override
  Future<InterestProfile?> getInterestProfile(String userId) async {
    final data = await _load(_key('interests', userId));
    return data != null ? InterestProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveInterestProfile(InterestProfile profile) =>
      _save(_key('interests', profile.userId), profile.toJson());

  // ── Lifestyle Profile ─────────────────────────────────────────────────────

  @override
  Future<LifestyleProfile?> getLifestyleProfile(String userId) async {
    final data = await _load(_key('lifestyle', userId));
    return data != null ? LifestyleProfile.fromJson(data) : null;
  }

  @override
  Future<bool> saveLifestyleProfile(LifestyleProfile profile) =>
      _save(_key('lifestyle', profile.userId), profile.toJson());

  // ── Relationship Preferences ──────────────────────────────────────────────

  @override
  Future<RelationshipPreferences?> getRelationshipPreferences(
    String userId,
  ) async {
    final data = await _load(_key('rel_prefs', userId));
    return data != null ? RelationshipPreferences.fromJson(data) : null;
  }

  @override
  Future<bool> saveRelationshipPreferences(RelationshipPreferences prefs) =>
      _save(_key('rel_prefs', prefs.userId), prefs.toJson());

  // ── Social Preferences ────────────────────────────────────────────────────

  @override
  Future<SocialPreferences?> getSocialPreferences(String userId) async {
    final data = await _load(_key('social_prefs', userId));
    return data != null ? SocialPreferences.fromJson(data) : null;
  }

  @override
  Future<bool> saveSocialPreferences(SocialPreferences prefs) =>
      _save(_key('social_prefs', prefs.userId), prefs.toJson());

  // ── Physical Profile ──────────────────────────────────────────────────────

  @override
  Future<PhysicalProfile?> getPhysicalProfile(String userId) async {
    final data = await _load(_key('physical', userId));
    return data != null ? PhysicalProfile.fromJson(data) : null;
  }

  @override
  Future<bool> savePhysicalProfile(PhysicalProfile profile) =>
      _save(_key('physical', profile.userId), profile.toJson());

  // ── Profile Media ─────────────────────────────────────────────────────────

  @override
  Future<List<ProfileMedia>> getProfileMedia(String userId) async {
    final list = await _loadList(_listKey('media', userId));
    return list.map(ProfileMedia.fromJson).toList();
  }

  @override
  Future<bool> saveProfileMedia(ProfileMedia media) async {
    final list = await _loadList(_listKey('media', media.userId));
    final idx = list.indexWhere((e) => e['id'] == media.id);
    if (idx >= 0) {
      list[idx] = media.toJson();
    } else {
      list.add(media.toJson());
    }
    return _saveList(_listKey('media', media.userId), list);
  }

  @override
  Future<bool> deleteProfileMedia(String mediaId) async {
    // We need to scan all users — not ideal for local, but keep it simple.
    // In practice callers pass userId; we store a lookup key by mediaId.
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith('vyom_media_list_'));
    for (final key in keys) {
      final list = await _loadList(key);
      final filtered = list.where((e) => e['id'] != mediaId).toList();
      if (filtered.length != list.length) {
        return _saveList(key, filtered);
      }
    }
    return false;
  }

  @override
  Future<bool> reorderMedia(String userId, List<String> orderedIds) async {
    final list = await _loadList(_listKey('media', userId));
    final map = {for (final e in list) e['id'] as String: e};
    final reordered = <Map<String, dynamic>>[];
    for (int i = 0; i < orderedIds.length; i++) {
      final item = map[orderedIds[i]];
      if (item != null) {
        reordered.add({...item, 'sort_order': i});
      }
    }
    return _saveList(_listKey('media', userId), reordered);
  }

  // ── Profile Prompts ───────────────────────────────────────────────────────

  @override
  Future<List<ProfilePrompt>> getProfilePrompts(String userId) async {
    final list = await _loadList(_listKey('prompts', userId));
    return list.map(ProfilePrompt.fromJson).toList();
  }

  @override
  Future<bool> saveProfilePrompt(ProfilePrompt prompt) async {
    final list = await _loadList(_listKey('prompts', prompt.userId));
    final idx = list.indexWhere((e) => e['id'] == prompt.id);
    if (idx >= 0) {
      list[idx] = prompt.toJson();
    } else {
      list.add(prompt.toJson());
    }
    return _saveList(_listKey('prompts', prompt.userId), list);
  }

  @override
  Future<bool> deleteProfilePrompt(String promptId) async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where(
      (k) => k.startsWith('vyom_prompts_list_'),
    );
    for (final key in keys) {
      final list = await _loadList(key);
      final filtered = list.where((e) => e['id'] != promptId).toList();
      if (filtered.length != list.length) {
        return _saveList(key, filtered);
      }
    }
    return false;
  }

  // ── Profile Visibility ────────────────────────────────────────────────────

  @override
  Future<ProfileVisibility?> getProfileVisibility(String userId) async {
    final data = await _load(_key('visibility', userId));
    return data != null ? ProfileVisibility.fromJson(data) : null;
  }

  @override
  Future<bool> saveProfileVisibility(ProfileVisibility visibility) =>
      _save(_key('visibility', visibility.userId), visibility.toJson());

  // ── Consent Records ───────────────────────────────────────────────────────

  @override
  Future<List<ConsentRecord>> getConsentRecords(String userId) async {
    final list = await _loadList(_listKey('consents', userId));
    return list.map(ConsentRecord.fromJson).toList();
  }

  @override
  Future<bool> saveConsentRecord(ConsentRecord record) async {
    final list = await _loadList(_listKey('consents', record.userId));
    final idx = list.indexWhere((e) => e['id'] == record.id);
    if (idx >= 0) {
      list[idx] = record.toJson();
    } else {
      list.add(record.toJson());
    }
    return _saveList(_listKey('consents', record.userId), list);
  }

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
    final existing = await getOnboardingProgress(userId);
    final progress =
        (existing ??
                OnboardingProgress(userId: userId, lastSavedAt: DateTime.now()))
            .copyWith(
              currentStep: 17,
              completedSteps: List.generate(17, (i) => i + 1),
              completionStatus: 'completed',
              lastSavedAt: DateTime.now(),
            );
    return saveOnboardingProgress(progress);
  }
}

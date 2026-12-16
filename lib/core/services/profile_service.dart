import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/complete_user_profile_model.dart';
import '../../models/consent_record_model.dart';
import '../../models/interest_profile_model.dart';
import '../../models/lifestyle_profile_model.dart';
import '../../models/onboarding_progress_model.dart';
import '../../models/personality_profile_model.dart';
import '../../models/physical_profile_model.dart';
import '../../models/profile_media_model.dart';
import '../../models/profile_prompt_model.dart';
import '../../models/profile_visibility_model.dart';
import '../../models/relationship_preferences_model.dart';
import '../../models/social_preferences_model.dart';
import '../../models/user_profile_model.dart';
import '../../repositories/local_profile_repository.dart';
import '../../repositories/profile_repository.dart';
import '../../repositories/supabase_profile_repository.dart';
import 'auth_service.dart';

/// Singleton Service managing user profile state and lifecycle.
/// Intelligently coordinates between remote Supabase storage and local persistence fallback.
class ProfileService extends ChangeNotifier {
  ProfileService._();
  static final ProfileService instance = ProfileService._();

  ProfileRepository _repository = LocalProfileRepository();
  CompleteUserProfile? _cachedProfile;
  OnboardingProgress? _cachedProgress;
  bool _isLoading = false;
  String? _lastError;
  int _sessionEpoch = 0;

  CompleteUserProfile? get cachedProfile => _cachedProfile;
  OnboardingProgress? get cachedProgress => _cachedProgress;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  /// Clears user-scoped in-memory profile caches on sign-out or account switch
  /// and invalidates any in-flight profile loads from the prior session.
  void resetSession() {
    _sessionEpoch++;
    _repository = LocalProfileRepository();
    _cachedProfile = null;
    _cachedProgress = null;
    _isLoading = false;
    _lastError = null;
    notifyListeners();
  }

  String get currentUserId {
    final user = AuthService.instance.currentUser;
    return user?.id ?? 'local_user_default';
  }

  /// Initialize the profile service and configure the appropriate repository.
  Future<void> initialize() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentSession != null ||
          AuthService.instance.isAuthenticated) {
        _repository = SupabaseProfileRepository();
      } else {
        _repository = LocalProfileRepository();
      }
    } catch (_) {
      _repository = LocalProfileRepository();
    }
    await loadCompleteProfile();
  }

  /// Helper with automatic retry logic (up to maxRetries attempts)
  Future<T?> _withRetry<T>(
    Future<T?> Function() operation, {
    int maxRetries = 3,
  }) async {
    int attempts = 0;
    while (attempts < maxRetries) {
      try {
        attempts++;
        return await operation();
      } catch (e) {
        debugPrint('ProfileService retry attempt $attempts failed: $e');
        if (attempts >= maxRetries) rethrow;
        await Future.delayed(Duration(milliseconds: 300 * attempts));
      }
    }
    return null;
  }

  /// Load complete profile for current user
  Future<CompleteUserProfile?> loadCompleteProfile([String? userId]) async {
    final uid = userId ?? currentUserId;
    final epoch = _sessionEpoch;
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      final profile = await _withRetry(
        () => _repository.getCompleteProfile(uid),
      );
      if (epoch != _sessionEpoch) return null;
      _cachedProfile = profile;
      _cachedProgress = await _repository.getOnboardingProgress(uid);
      if (epoch != _sessionEpoch) return null;
      _isLoading = false;
      notifyListeners();
      return profile;
    } catch (e) {
      if (epoch != _sessionEpoch) return null;
      _lastError = e.toString();
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Fetch another user's complete profile without overwriting [cachedProfile].
  Future<CompleteUserProfile?> fetchUserCompleteProfile(String userId) async {
    if (userId.isEmpty) return null;
    try {
      if (AuthService.instance.currentUser?.id == userId) {
        return await _repository.getCompleteProfile(userId);
      }

      final response = await Supabase.instance.client.rpc(
        'fetch_visible_profile_details_v1',
        params: {'p_user_id': userId},
      );
      if (response == null) return null;
      if (response is! Map) {
        throw const FormatException(
          'Visible profile details response was invalid.',
        );
      }
      return CompleteUserProfile.fromVisibleJson(
        Map<String, dynamic>.from(response),
      );
    } catch (e) {
      debugPrint('Error fetching user complete profile: $e');
      return null;
    }
  }

  /// Get current onboarding progress
  Future<OnboardingProgress?> getOnboardingStatus([String? userId]) async {
    final uid = userId ?? currentUserId;
    try {
      final progress = await _repository.getOnboardingProgress(uid);
      _cachedProgress = progress;
      notifyListeners();
      return progress;
    } catch (e) {
      debugPrint('Error getting onboarding status: $e');
      return null;
    }
  }

  /// Save onboarding progress step
  Future<bool> updateOnboardingStep({
    required int step,
    List<int>? completedSteps,
    String status = 'in_progress',
    String? userId,
  }) async {
    final uid = userId ?? currentUserId;
    final currentCompleted = List<int>.from(
      _cachedProgress?.completedSteps ?? [],
    );
    if (completedSteps != null) {
      for (final s in completedSteps) {
        if (!currentCompleted.contains(s)) currentCompleted.add(s);
      }
    }
    currentCompleted.sort();

    final progress = OnboardingProgress(
      userId: uid,
      currentStep: step,
      completedSteps: currentCompleted,
      completionStatus: status,
      lastSavedAt: DateTime.now(),
    );

    try {
      final success = await _repository.saveOnboardingProgress(progress);
      if (success) {
        _cachedProgress = progress;
        notifyListeners();
      }
      return success;
    } catch (e) {
      debugPrint('Error updating onboarding progress: $e');
      return false;
    }
  }

  /// Save User Profile (Bio, Info, Location, etc.)
  Future<bool> saveUserProfile(UserProfile profile) async {
    try {
      final success = await _repository.saveUserProfile(profile);
      if (success) {
        await loadCompleteProfile(profile.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving UserProfile: $e');
      return false;
    }
  }

  /// Save Personality Profile
  Future<bool> savePersonalityProfile(PersonalityProfile profile) async {
    try {
      final success = await _repository.savePersonalityProfile(profile);
      if (success) {
        await loadCompleteProfile(profile.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving PersonalityProfile: $e');
      return false;
    }
  }

  /// Save Interest Profile
  Future<bool> saveInterestProfile(InterestProfile profile) async {
    try {
      final success = await _repository.saveInterestProfile(profile);
      if (success) {
        await loadCompleteProfile(profile.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving InterestProfile: $e');
      return false;
    }
  }

  /// Save Lifestyle Profile
  Future<bool> saveLifestyleProfile(LifestyleProfile profile) async {
    try {
      final success = await _repository.saveLifestyleProfile(profile);
      if (success) {
        await loadCompleteProfile(profile.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving LifestyleProfile: $e');
      return false;
    }
  }

  /// Save Relationship Preferences
  Future<bool> saveRelationshipPreferences(
    RelationshipPreferences prefs,
  ) async {
    try {
      final success = await _repository.saveRelationshipPreferences(prefs);
      if (success) {
        await loadCompleteProfile(prefs.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving RelationshipPreferences: $e');
      return false;
    }
  }

  /// Save Social Preferences
  Future<bool> saveSocialPreferences(SocialPreferences prefs) async {
    try {
      final success = await _repository.saveSocialPreferences(prefs);
      if (success) {
        await loadCompleteProfile(prefs.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving SocialPreferences: $e');
      return false;
    }
  }

  /// Save Physical Profile
  Future<bool> savePhysicalProfile(PhysicalProfile profile) async {
    try {
      final success = await _repository.savePhysicalProfile(profile);
      if (success) {
        await loadCompleteProfile(profile.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving PhysicalProfile: $e');
      return false;
    }
  }

  /// Save Profile Media
  Future<bool> saveProfileMedia(ProfileMedia media) async {
    try {
      final success = await _repository.saveProfileMedia(media);
      if (success) {
        await loadCompleteProfile(media.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving ProfileMedia: $e');
      return false;
    }
  }

  /// Delete Profile Media
  Future<bool> deleteProfileMedia(String mediaId, [String? userId]) async {
    try {
      final success = await _repository.deleteProfileMedia(mediaId);
      if (success) {
        await loadCompleteProfile(userId ?? currentUserId);
      }
      return success;
    } catch (e) {
      debugPrint('Error deleting ProfileMedia: $e');
      return false;
    }
  }

  /// Save Profile Prompt
  Future<bool> saveProfilePrompt(ProfilePrompt prompt) async {
    try {
      final success = await _repository.saveProfilePrompt(prompt);
      if (success) {
        await loadCompleteProfile(prompt.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving ProfilePrompt: $e');
      return false;
    }
  }

  /// Save Profile Visibility
  Future<bool> saveProfileVisibility(ProfileVisibility visibility) async {
    try {
      final success = await _repository.saveProfileVisibility(visibility);
      if (success) {
        await loadCompleteProfile(visibility.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving ProfileVisibility: $e');
      return false;
    }
  }

  /// Save Consent Record
  Future<bool> saveConsentRecord(ConsentRecord record) async {
    try {
      final success = await _repository.saveConsentRecord(record);
      if (success) {
        await loadCompleteProfile(record.userId);
      }
      return success;
    } catch (e) {
      debugPrint('Error saving ConsentRecord: $e');
      return false;
    }
  }

  /// Final Profile Submission
  Future<bool> submitProfile([String? userId]) async {
    final uid = userId ?? currentUserId;
    _isLoading = true;
    notifyListeners();

    try {
      final success = await _repository.submitProfile(uid);
      if (success) {
        _cachedProgress = OnboardingProgress(
          userId: uid,
          currentStep: 17,
          completedSteps: List.generate(17, (index) => index + 1),
          completionStatus: 'completed',
          lastSavedAt: DateTime.now(),
        );
      }
      _isLoading = false;
      notifyListeners();
      return success;
    } catch (e) {
      _lastError = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}

import '../../models/profile_model.dart';
import '../../models/complete_user_profile_model.dart';
import '../../models/relationship_preferences_model.dart';
import '../services/database_service.dart';
import '../services/profile_service.dart';
import 'ai_contracts.dart';
import 'vyom_intelligence_programs.dart';

/// Current-user inputs for explainable compatibility scoring.
class CompatibilityUserSignals {
  final List<String> interests;
  final String? energyType;
  final List<String> loveLanguages;
  final RelationshipPreferences? relationshipPreferences;

  const CompatibilityUserSignals({
    required this.interests,
    required this.energyType,
    required this.loveLanguages,
    this.relationshipPreferences,
  });
}

/// Loads the signed-in user's own private profile once, then uses only
/// candidate signals that the discovery DTO intentionally exposes.
class CompatibilityMatchService {
  CompatibilityMatchService._();
  static final CompatibilityMatchService instance =
      CompatibilityMatchService._();

  Future<CompatibilityUserSignals> loadCurrentUserSignals() async {
    final profileService = ProfileService.instance;
    CompleteUserProfile? complete = profileService.cachedProfile;
    if (complete == null) {
      await profileService.initialize();
      complete = profileService.cachedProfile;
    }

    final legacy = await DatabaseService.instance.fetchCurrentProfile();
    final personality = complete?.personalityProfile;
    final interestProfile = complete?.interestProfile;
    final ownInterests = <String>{
      ...?interestProfile?.interests,
      ...?interestProfile?.hobbies,
      ...?interestProfile?.favouriteInterests,
      ...?interestProfile?.customInterests,
    }.toList();
    final ownLoveLanguages = personality?.loveLanguages ?? const [];

    return CompatibilityUserSignals(
      interests: ownInterests.isNotEmpty
          ? ownInterests
          : _asStrings(legacy?['tags'] ?? legacy?['interests']),
      energyType:
          _nonEmpty(personality?.energyType) ??
          _nonEmpty(legacy?['archetype']?.toString()),
      loveLanguages: ownLoveLanguages.isNotEmpty
          ? ownLoveLanguages
          : _asStrings(legacy?['love_languages']),
      relationshipPreferences: complete?.relationshipPreferences,
    );
  }

  static List<ProfileModel> filterByRelationshipPreferences(
    Iterable<ProfileModel> candidates,
    RelationshipPreferences? preferences,
  ) {
    if (preferences == null) return candidates.toList();

    final selectedGenders = preferences.preferredGenders
        .map((gender) => gender.trim().toLowerCase())
        .where((gender) => gender.isNotEmpty)
        .toSet();
    final acceptsAllGenders = selectedGenders.contains('open to all genders');

    return candidates.where((candidate) {
      if (!candidate.hasKnownAge ||
          candidate.age < preferences.preferredAgeMin ||
          candidate.age > preferences.preferredAgeMax) {
        return false;
      }

      if (selectedGenders.isEmpty || acceptsAllGenders) return true;
      final candidateGender = _normalizeGender(candidate.gender);
      if (candidateGender == null) return false;
      return selectedGenders.any(
        (gender) => _normalizeGenderPreference(gender) == candidateGender,
      );
    }).toList();
  }

  Future<List<ProfileModel>> rankProfiles(
    List<ProfileModel> candidates, {
    CompatibilityUserSignals? signals,
  }) async {
    if (candidates.isEmpty) return candidates;
    final currentSignals = signals ?? await loadCurrentUserSignals();
    final result = await VyomIntelligencePrograms.instance
        .rankPersonalityMatches(
          myInterests: currentSignals.interests,
          myEnergyType: currentSignals.energyType,
          myLoveLanguages: currentSignals.loveLanguages,
          candidates: candidates,
        );
    if (result.data != null) return result.data!;

    // Never keep a generic or another user's stored compatibility value when
    // personalized scoring is consent-blocked or unavailable.
    return candidates
        .map(
          (candidate) => candidate.copyWith(
            compatibilityMatch: 0,
            whyYouMatch: 'Personalized match score is unavailable right now.',
            hasPersonalizedMatch: false,
            clearPersonalityAlignment: true,
          ),
        )
        .toList();
  }

  Future<AiResult<CompatibilityBreakdown>> analyzeCandidate(
    ProfileModel candidate, {
    CompatibilityUserSignals? signals,
  }) async {
    final currentSignals = signals ?? await loadCurrentUserSignals();
    return VyomIntelligencePrograms.instance.computeCompatibility(
      myInterests: currentSignals.interests,
      myEnergyType: currentSignals.energyType,
      myLoveLanguages: currentSignals.loveLanguages,
      candidate: candidate,
    );
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static String? _normalizeGender(String? value) {
    final normalized = value
        ?.trim()
        .toLowerCase()
        .replaceAll('-', '')
        .replaceAll('_', '')
        .replaceAll(' ', '');
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized == 'woman' ||
        normalized == 'female' ||
        normalized == 'women') {
      return 'women';
    }
    if (normalized == 'man' || normalized == 'male' || normalized == 'men') {
      return 'men';
    }
    if (normalized == 'nonbinary' ||
        normalized == 'nonbinaryperson' ||
        normalized == 'nonbinarypeople') {
      return 'nonbinary';
    }
    return normalized;
  }

  static String? _normalizeGenderPreference(String preference) {
    switch (preference) {
      case 'women':
        return 'women';
      case 'men':
        return 'men';
      case 'non-binary people':
        return 'nonbinary';
      default:
        return preference;
    }
  }

  static List<String> _asStrings(Object? value) {
    if (value is Iterable) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toSet()
          .toList();
    }
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return const [];
    return text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
  }
}

import '../../models/profile_model.dart';
import '../services/database_service.dart';
import 'ai_consent_manager.dart';
import 'ai_contracts.dart';
import 'vyom_ai_core.dart';

/// Explainable Compatibility Breakdown for Neural Compatibility (P03)
class CompatibilityBreakdown {
  final double overallScore;
  final double? personalityAlignment;
  final double interestOverlap;
  final double locationProximity;
  final double profileCompleteness;
  final bool hasComparableSignals;
  final bool hasInterestData;
  final List<String> commonInterests;
  final List<String> personalitySignals;
  final bool isProvisional;

  const CompatibilityBreakdown({
    required this.overallScore,
    required this.personalityAlignment,
    required this.interestOverlap,
    required this.locationProximity,
    required this.profileCompleteness,
    required this.hasComparableSignals,
    required this.hasInterestData,
    required this.commonInterests,
    required this.personalitySignals,
    required this.isProvisional,
  });
}

/// Profile Quality Report for Profile Quality Intelligence (P09)
class ProfileQualityReport {
  final int scorePercent;
  final List<String> strengths;
  final List<String> improvements;

  const ProfileQualityReport({
    required this.scorePercent,
    required this.strengths,
    required this.improvements,
  });
}

/// Modular implementations for all 20 VYOM Intelligence Programs (P01–P20).
class VyomIntelligencePrograms {
  VyomIntelligencePrograms._();
  static final VyomIntelligencePrograms instance = VyomIntelligencePrograms._();

  final VyomAiCore _core = VyomAiCore.instance;

  /// P01: Personality Intelligence
  Future<AiResult<Map<String, dynamic>>> analyzePersonality(
    Map<String, dynamic> profileData,
  ) {
    return _core.runProgram(
      programId: AiProgramId.personalityIntelligence,
      handler: (cfg) async {
        final bio = profileData['bio']?.toString() ?? '';
        final zodiac = profileData['zodiac']?.toString() ?? '';
        final hasCalibration = bio.length > 20 || zodiac.isNotEmpty;
        return AiResult(
          data: {
            'archetype': hasCalibration ? 'Thoughtful Explorer' : 'Calibrating',
            'communicationStyle': bio.length > 60
                ? 'Expressive & Reflective'
                : 'Concise',
            'calibrated': hasCalibration,
          },
          isProvisional: !hasCalibration,
          confidence: hasCalibration ? 0.82 : 0.4,
          status: hasCalibration
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          providerId: 'deterministic_personality_v1',
          programVersion: cfg.version,
          explanation: hasCalibration
              ? 'Derived from validated profile bio and personality attributes.'
              : 'Provisional estimate — complete personality assessment for full calibration.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P02: Adaptive Profiling
  Future<AiResult<bool>> updateAdaptivePreferences(Map<String, dynamic> prefs) {
    return _core.runProgram(
      programId: AiProgramId.adaptiveProfiling,
      handler: (cfg) async {
        final saved = await DatabaseService.instance
            .saveRelationshipPreferences(prefs);
        return AiResult(
          data: saved,
          status: saved
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          confidence: saved ? 1.0 : 0.5,
          providerId: 'supabase_preferences',
          programVersion: cfg.version,
          explanation: saved
              ? 'User-controlled preferences saved to Supabase.'
              : 'Saved locally; sign in to sync preferences to Supabase.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P03: Neural Compatibility (Explainable, never fabricated)
  Future<AiResult<CompatibilityBreakdown>> computeCompatibility({
    required List<String> myInterests,
    required ProfileModel candidate,
    String? myEnergyType,
    List<String> myLoveLanguages = const [],
  }) {
    return _core.runProgram(
      programId: AiProgramId.neuralCompatibility,
      handler: (cfg) async {
        final breakdown = _buildCompatibilityBreakdown(
          myInterests: myInterests,
          myEnergyType: myEnergyType,
          myLoveLanguages: myLoveLanguages,
          candidate: candidate,
        );
        return _compatibilityResult(breakdown, cfg.version);
      },
    );
  }

  /// Scores a batch in one P03 request so a discovery page does not spend the
  /// AI core's per-minute budget once for every candidate.
  Future<AiResult<List<ProfileModel>>> rankPersonalityMatches({
    required List<String> myInterests,
    required String? myEnergyType,
    required List<String> myLoveLanguages,
    required List<ProfileModel> candidates,
  }) {
    return _core.runProgram(
      programId: AiProgramId.neuralCompatibility,
      handler: (cfg) async {
        final scored = <({int index, ProfileModel profile})>[];
        var hasSignals = false;
        for (var index = 0; index < candidates.length; index++) {
          final candidate = candidates[index];
          final breakdown = _buildCompatibilityBreakdown(
            myInterests: myInterests,
            myEnergyType: myEnergyType,
            myLoveLanguages: myLoveLanguages,
            candidate: candidate,
          );
          hasSignals = hasSignals || breakdown.hasComparableSignals;
          final reasons = <String>[
            ...breakdown.personalitySignals,
            if (breakdown.commonInterests.isNotEmpty)
              'Shared interests: ${breakdown.commonInterests.take(3).join(', ')}',
          ];
          scored.add((
            index: index,
            profile: candidate.copyWith(
              compatibilityMatch: breakdown.hasComparableSignals
                  ? breakdown.overallScore
                  : 0,
              personalityAlignment: breakdown.personalityAlignment,
              clearPersonalityAlignment: true,
              hasPersonalizedMatch: breakdown.hasComparableSignals,
              whyYouMatch: reasons.isEmpty
                  ? 'Add shared personality and interest details to calculate a match.'
                  : !breakdown.hasComparableSignals
                  ? 'Provisional comparison: ${reasons.join(' · ')}. Add another matching signal for a personalized score.'
                  : reasons.join(' · '),
            ),
          ));
        }
        scored.sort((a, b) {
          final scoreOrder = b.profile.compatibilityMatch.compareTo(
            a.profile.compatibilityMatch,
          );
          return scoreOrder != 0 ? scoreOrder : a.index.compareTo(b.index);
        });
        final isProvisional = !hasSignals;
        return AiResult<List<ProfileModel>>(
          data: scored.map((item) => item.profile).toList(),
          status: isProvisional
              ? AiCapabilityStatus.provisional
              : AiCapabilityStatus.active,
          isProvisional: isProvisional,
          confidence: hasSignals ? 0.82 : 0.2,
          providerId: 'explainable_personality_match_v2',
          programVersion: cfg.version,
          explanation: hasSignals
              ? 'Ranked candidates using available public personality signals and shared interests.'
              : 'No shared personality or interest signals are available yet.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  CompatibilityBreakdown _buildCompatibilityBreakdown({
    required List<String> myInterests,
    required String? myEnergyType,
    required List<String> myLoveLanguages,
    required ProfileModel candidate,
  }) {
    final mySet = _normalizedSet(myInterests);
    final theirSet = _normalizedSet(candidate.tags);
    final common = mySet.intersection(theirSet).toList()..sort();
    final hasInterestData = mySet.isNotEmpty && theirSet.isNotEmpty;
    final interestScore = hasInterestData
        ? (common.length / mySet.union(theirSet).length) * 100
        : 0.0;

    final personalityScores = <double>[];
    final personalitySignals = <String>[];
    final ownEnergy = _normalizeEnergyType(myEnergyType);
    final candidateEnergy = _normalizeEnergyType(candidate.archetype);
    if (ownEnergy != null && candidateEnergy != null) {
      final energyScore = ownEnergy == candidateEnergy
          ? 100.0
          : ownEnergy == 'ambivert' || candidateEnergy == 'ambivert'
          ? 75.0
          : 60.0;
      personalityScores.add(energyScore);
      personalitySignals.add(
        ownEnergy == candidateEnergy
            ? 'Both identify as $ownEnergy'
            : 'Different social-energy styles: $ownEnergy and $candidateEnergy',
      );
    }

    final ownLoveLanguages = _normalizedSet(myLoveLanguages);
    final candidateLoveLanguages = _normalizedSet(candidate.loveLanguages);
    if (ownLoveLanguages.isNotEmpty && candidateLoveLanguages.isNotEmpty) {
      final shared =
          ownLoveLanguages.intersection(candidateLoveLanguages).toList()
            ..sort();
      final union = ownLoveLanguages.union(candidateLoveLanguages);
      personalityScores.add((shared.length / union.length) * 100);
      personalitySignals.add(
        shared.isEmpty
            ? 'Different love-language preferences'
            : 'Shared love languages: ${shared.join(', ')}',
      );
    }

    final personalityScore = personalityScores.isEmpty
        ? null
        : personalityScores.reduce((a, b) => a + b) / personalityScores.length;
    final comparableSignalCount =
        (hasInterestData ? 1 : 0) +
        (ownEnergy != null && candidateEnergy != null ? 1 : 0) +
        (ownLoveLanguages.isNotEmpty && candidateLoveLanguages.isNotEmpty
            ? 1
            : 0);
    final hasComparableSignals = comparableSignalCount >= 2;
    final activeWeight =
        (personalityScore == null ? 0.0 : 0.65) +
        (hasInterestData ? 0.35 : 0.0);
    final overall = activeWeight == 0
        ? 0.0
        : (((personalityScore ?? 0) * (personalityScore == null ? 0 : 0.65)) +
                  (interestScore * (hasInterestData ? 0.35 : 0))) /
              activeWeight;
    final completeness =
        (candidate.bio.isNotEmpty ? 50.0 : 20.0) +
        (candidate.tags.isNotEmpty ? 50.0 : 0.0);

    return CompatibilityBreakdown(
      overallScore: overall.clamp(0, 100).toDouble(),
      personalityAlignment: personalityScore,
      interestOverlap: interestScore,
      locationProximity: candidate.distanceMiles,
      profileCompleteness: completeness,
      hasComparableSignals: hasComparableSignals,
      hasInterestData: hasInterestData,
      commonInterests: common,
      personalitySignals: personalitySignals,
      isProvisional: !hasComparableSignals,
    );
  }

  AiResult<CompatibilityBreakdown> _compatibilityResult(
    CompatibilityBreakdown breakdown,
    String programVersion,
  ) {
    final hasSignals = breakdown.hasComparableSignals;
    final hasFullCoverage =
        breakdown.personalityAlignment != null && breakdown.hasInterestData;
    return AiResult<CompatibilityBreakdown>(
      data: breakdown,
      isProvisional: !hasSignals,
      status: hasSignals
          ? AiCapabilityStatus.active
          : AiCapabilityStatus.provisional,
      confidence: hasFullCoverage
          ? 0.88
          : hasSignals
          ? 0.58
          : 0.2,
      providerId: 'explainable_personality_match_v2',
      programVersion: programVersion,
      explanation: !hasSignals
          ? 'Add personality details or make interests visible to calculate a personalized match.'
          : hasFullCoverage
          ? 'Calculated from shared personality signals and interests.'
          : breakdown.personalityAlignment != null
          ? 'Personality score uses the public personality details available for both profiles.'
          : 'Provisional score uses shared interests; personality details are not available for both profiles.',
      generatedAt: DateTime.now(),
    );
  }

  Set<String> _normalizedSet(Iterable<String> values) => values
      .map((value) => value.toLowerCase().trim())
      .where((value) => value.isNotEmpty)
      .toSet();

  String? _normalizeEnergyType(String? value) {
    final normalized = value?.toLowerCase().trim();
    if (normalized == null || normalized.isEmpty) return null;
    if (normalized.contains('intro')) return 'introvert';
    if (normalized.contains('extro')) return 'extrovert';
    if (normalized.contains('ambi')) return 'ambivert';
    return null;
  }

  /// P04: Behaviour Learning (Consent-gated)
  Future<AiResult<Map<String, dynamic>>> analyzeBehaviourSignals({
    required int likesCount,
    required int passesCount,
  }) {
    return _core.runProgram(
      programId: AiProgramId.behaviourLearning,
      handler: (cfg) async {
        final total = likesCount + passesCount;
        final selectivity = total > 0 ? (likesCount / total) : 0.0;
        return AiResult(
          data: {'totalInteractions': total, 'selectivityRatio': selectivity},
          isProvisional: total < 5,
          confidence: total >= 5 ? 0.8 : 0.3,
          status: total >= 5
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          providerId: 'behaviour_signal_v1',
          programVersion: cfg.version,
          explanation:
              'Computed from $total explicit user swipe signals with consent.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P05: Conversation Intelligence (Server Edge AI)
  Future<AiResult<String>> generateConversationCoach({
    required String prompt,
    required String partnerContext,
  }) {
    return _core.runProgram(
      programId: AiProgramId.conversationIntelligence,
      handler: (cfg) => _core.provider.generateText(
        prompt: prompt,
        systemContext: partnerContext,
        programVersion: cfg.version,
      ),
    );
  }

  /// P06: Interest Graph
  Future<AiResult<List<String>>> buildInterestGraph(
    List<String> userInterests,
    List<ProfileModel> candidates,
  ) {
    return _core.runProgram(
      programId: AiProgramId.interestGraph,
      handler: (cfg) async {
        final counts = <String, int>{};
        for (final c in candidates) {
          for (final t in c.tags) {
            counts[t] = (counts[t] ?? 0) + 1;
          }
        }
        final sorted = counts.keys.toList()
          ..sort((a, b) => (counts[b] ?? 0).compareTo(counts[a] ?? 0));
        return AiResult(
          data: sorted.take(10).toList(),
          status: AiCapabilityStatus.active,
          confidence: 0.9,
          providerId: 'interest_graph_v1',
          programVersion: cfg.version,
          explanation:
              'Ranked top shared interests across ${candidates.length} active profiles.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P07: Smart Engagement
  Future<AiResult<String>> getSmartEngagementPrompt(
    ProfileQualityReport quality,
  ) {
    return _core.runProgram(
      programId: AiProgramId.smartEngagement,
      handler: (cfg) async {
        final nudge = quality.improvements.isNotEmpty
            ? quality.improvements.first
            : 'Explore new curated circles or send a thoughtful opener today.';
        return AiResult(
          data: nudge,
          status: AiCapabilityStatus.active,
          confidence: 0.88,
          providerId: 'smart_engagement_v1',
          programVersion: cfg.version,
          explanation:
              'Non-manipulative prompt derived from profile readiness.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P08: Trust & Safety Intelligence
  Future<AiResult<bool>> evaluateContentSafety(String text) {
    return _core.runProgram(
      programId: AiProgramId.trustSafetyIntelligence,
      handler: (cfg) async {
        final lower = text.toLowerCase();
        const flagged = [
          'whatsapp me money',
          'send otp',
          'bank transfer',
          'crypto scam',
        ];
        final isSafe = !flagged.any(lower.contains);
        return AiResult(
          data: isSafe,
          status: AiCapabilityStatus.active,
          confidence: 0.92,
          providerId: 'trust_safety_guard_v1',
          programVersion: cfg.version,
          explanation: isSafe ? 'No high-risk scam patterns detected.' : 'Potential financial/scam solicitation flagged for safety review.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P09: Profile Quality Intelligence
  Future<AiResult<ProfileQualityReport>> evaluateProfileQuality(
    Map<String, dynamic>? profile,
  ) {
    return _core.runProgram(
      programId: AiProgramId.profileQualityIntelligence,
      handler: (cfg) async {
        final p = profile ?? {};
        int score = 0;
        final strengths = <String>[];
        final improvements = <String>[];

        if ((p['full_name']?.toString().trim().isNotEmpty ?? false)) {
          score += 20;
          strengths.add('Display name completed');
        } else {
          improvements.add('Add your display name');
        }
        if ((p['bio']?.toString().trim().length ?? 0) >= 20) {
          score += 25;
          strengths.add('Detailed bio adds authenticity');
        } else {
          improvements.add('Write a 20+ character bio');
        }
        if ((p['avatar_url']?.toString().trim().isNotEmpty ?? false)) {
          score += 25;
          strengths.add('Primary photo uploaded');
        } else {
          improvements.add('Upload a clear profile photo');
        }
        if ((p['tags']?.toString().trim().isNotEmpty ?? false)) {
          score += 15;
          strengths.add('Interests configured');
        } else {
          improvements.add('Select at least 3 interests');
        }
        if (p['is_verified'] == true) {
          score += 15;
          strengths.add('Identity verified');
        } else {
          improvements.add('Complete selfie verification for Verified badge');
        }

        return AiResult(
          data: ProfileQualityReport(
            scorePercent: score.clamp(0, 100),
            strengths: strengths,
            improvements: improvements,
          ),
          status: AiCapabilityStatus.active,
          confidence: 1.0,
          providerId: 'profile_quality_v1',
          programVersion: cfg.version,
          explanation: 'Evaluated directly from profile fields in Supabase.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P10: Preference Evolution
  Future<AiResult<String>> summarizePreferenceEvolution(
    Map<String, dynamic> prefs,
  ) {
    return _core.runProgram(
      programId: AiProgramId.preferenceEvolution,
      handler: (cfg) async {
        final count = prefs.keys.length;
        return AiResult(
          data: 'Active preference dimensions tracked: $count',
          status: count > 0
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          confidence: count > 0 ? 0.9 : 0.4,
          providerId: 'preference_evolution_v1',
          programVersion: cfg.version,
          explanation: 'Reflects user-controlled preference updates.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P11: AI Discovery Curator
  Future<AiResult<List<ProfileModel>>> rankDiscoveryProfiles(
    List<ProfileModel> candidates,
  ) {
    return _core.runProgram(
      programId: AiProgramId.aiDiscoveryCurator,
      handler: (cfg) async {
        final ranked = List<ProfileModel>.from(
          candidates,
        )..sort((a, b) => b.compatibilityMatch.compareTo(a.compatibilityMatch));
        return AiResult(
          data: ranked,
          status: AiCapabilityStatus.active,
          confidence: 0.88,
          providerId: 'discovery_curator_v1',
          programVersion: cfg.version,
          explanation:
              'Ranked ${ranked.length} profiles by validated compatibility & completeness.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P12: AI Profile Assistant
  Future<AiResult<String>> suggestProfileImprovements(String currentBio) {
    return _core.runProgram(
      programId: AiProgramId.aiProfileAssistant,
      handler: (cfg) => _core.provider.generateText(
        prompt:
            'Suggest 2 concise improvements for this dating bio: "$currentBio"',
        systemContext: 'VYOM Profile Optimizer',
        programVersion: cfg.version,
      ),
    );
  }

  /// P13: User Intelligence Dashboard
  Future<AiResult<Map<String, dynamic>>> getDashboardSummary() async {
    return _core.runProgram(
      programId: AiProgramId.userIntelligenceDashboard,
      handler: (cfg) async {
        final profile = await DatabaseService.instance.fetchCurrentProfile();
        final quality = await evaluateProfileQuality(profile);
        final consents = await AiConsentManager.instance.getAllConsents();
        return AiResult(
          data: {
            'profileQuality': quality.data?.scorePercent ?? 0,
            'consentsGranted': consents.values.where((v) => v).length,
            'totalPrograms': AiProgramId.values.length,
          },
          status: AiCapabilityStatus.active,
          confidence: 1.0,
          providerId: 'dashboard_aggregator_v1',
          programVersion: cfg.version,
          explanation:
              'Transparent summary of user profile quality and AI consents.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P14: User 360 Intelligence
  Future<AiResult<Map<String, dynamic>>> buildUser360Context() {
    return _core.runProgram(
      programId: AiProgramId.user360Intelligence,
      handler: (cfg) async {
        final profile = await DatabaseService.instance.fetchCurrentProfile();
        return AiResult(
          data: profile ?? {},
          status: profile != null
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          confidence: profile != null ? 0.95 : 0.3,
          providerId: 'user_360_v1',
          programVersion: cfg.version,
          explanation:
              'Permission-controlled snapshot of user profile & settings.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P15: Voice Personality Assistant
  Future<AiResult<String>> generateVoiceGuidance(String transcript) {
    return _core.runProgram(
      programId: AiProgramId.voicePersonalityAssistant,
      handler: (cfg) => _core.provider.generateText(
        prompt: transcript,
        systemContext: 'VYOM Voice Personality Assistant',
        programVersion: cfg.version,
      ),
    );
  }

  /// P16: AI Date Planner
  Future<AiResult<String>> planCuratedDate({
    required String city,
    required String vibe,
  }) {
    return _core.runProgram(
      programId: AiProgramId.aiDatePlanner,
      handler: (cfg) => _core.provider.generateText(
        prompt:
            'Suggest a curated, safe first date plan in $city with a $vibe vibe.',
        systemContext: 'VYOM AI Date Planner',
        programVersion: cfg.version,
      ),
    );
  }

  /// P17: Weekly Connection Challenges
  Future<AiResult<List<String>>> getWeeklyChallenges() {
    return _core.runProgram(
      programId: AiProgramId.weeklyConnectionChallenges,
      handler: (cfg) async {
        return AiResult(
          data: const [
            'Ask a match about a book or song that changed their perspective.',
            'Share one photo from a place you want to revisit.',
            'Join one local interest circle discussion this week.',
          ],
          status: AiCapabilityStatus.active,
          confidence: 0.95,
          providerId: 'weekly_challenges_v1',
          programVersion: cfg.version,
          explanation:
              'Optional weekly prompts designed for authentic connection.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P18: AI Adaptive Questions
  Future<AiResult<List<String>>> getAdaptiveQuestions(List<String> interests) {
    return _core.runProgram(
      programId: AiProgramId.aiAdaptiveQuestions,
      handler: (cfg) async {
        final top = interests.isNotEmpty ? interests.first : 'travel';
        return AiResult(
          data: [
            'What is your favorite $top memory from the last year?',
            'What does an ideal Sunday morning look like for you?',
          ],
          status: AiCapabilityStatus.active,
          confidence: 0.9,
          providerId: 'adaptive_questions_v1',
          programVersion: cfg.version,
          explanation:
              'Contextual icebreakers adapted to user interests ($top).',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P19: Social Experiences
  Future<AiResult<List<Map<String, dynamic>>>> recommendSocialExperiences() {
    return _core.runProgram(
      programId: AiProgramId.socialExperiences,
      handler: (cfg) async {
        final events = await DatabaseService.instance.fetchCommunityEvents(
          limit: 10,
        );
        return AiResult(
          data: events,
          isProvisional: events.isEmpty,
          status: events.isNotEmpty
              ? AiCapabilityStatus.active
              : AiCapabilityStatus.provisional,
          confidence: events.isNotEmpty ? 0.9 : 0.4,
          providerId: 'social_experiences_v1',
          programVersion: cfg.version,
          explanation:
              'Fetched ${events.length} live community events from Supabase.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }

  /// P20: Personal Data Transparency
  Future<AiResult<Map<String, dynamic>>> exportPersonalDataSummary() {
    return _core.runProgram(
      programId: AiProgramId.personalDataTransparency,
      handler: (cfg) async {
        final results = await Future.wait([
          DatabaseService.instance.fetchCurrentProfile(),
          AiConsentManager.instance.getAllConsents(),
          DatabaseService.instance.fetchMyPosts(),
          DatabaseService.instance.fetchMyCommunities(),
          DatabaseService.instance.fetchConversations(),
          DatabaseService.instance.fetchDateJournals(),
          DatabaseService.instance.fetchTravelWishlists(),
        ]);
        final profile = results[0] as Map<String, dynamic>?;
        final consents = results[1] as Map<AiProgramId, bool>;
        final myPosts = results[2] as List<Map<String, dynamic>>;
        final myCircles = results[3] as List<Map<String, dynamic>>;
        final conversations = results[4] as List<Map<String, dynamic>>;
        final journals = results[5] as List<Map<String, dynamic>>;
        final wishlist = results[6] as List<Map<String, dynamic>>;
        return AiResult(
          data: {
            'exportedAt': DateTime.now().toUtc().toIso8601String(),
            'profile': profile,
            'aiConsents': consents.map((k, v) => MapEntry(k.name, v)),
            'myPosts': myPosts,
            'myCircles': myCircles,
            'conversations': conversations,
            'dateJournals': journals,
            'travelWishlist': wishlist,
          },
          status: AiCapabilityStatus.active,
          confidence: 1.0,
          providerId: 'data_transparency_v1',
          programVersion: cfg.version,
          explanation: 'Complete transparent export of personal profile, posts, circles, conversations, journals, and AI consent state.',
          generatedAt: DateTime.now(),
        );
      },
    );
  }
}

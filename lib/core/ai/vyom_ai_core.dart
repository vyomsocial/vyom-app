import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'ai_consent_manager.dart';
import 'ai_contracts.dart';
import 'ai_providers.dart';

/// Centralized VYOM AI Orchestrator
/// Manages the 20-program registry, consent gates, rate limiting, audit trail,
/// and provider abstraction.
class VyomAiCore {
  VyomAiCore._();
  static final VyomAiCore instance = VyomAiCore._();

  AiProvider _provider = SupabaseEdgeAiProvider();
  final Queue<DateTime> _recentCalls = Queue<DateTime>();
  static const int maxCallsPerMinute = 20;

  void setProvider(AiProvider provider) {
    _provider = provider;
  }

  AiProvider get provider => _provider;

  static const Map<AiProgramId, AiProgramConfig> registry = {
    AiProgramId.personalityIntelligence: AiProgramConfig(
      id: AiProgramId.personalityIntelligence,
      code: 'P01',
      name: 'Personality Intelligence',
      version: '1.0.0',
      description: 'Derives explainable personality insights from validated quiz & bio dimensions.',
    ),
    AiProgramId.adaptiveProfiling: AiProgramConfig(
      id: AiProgramId.adaptiveProfiling,
      code: 'P02',
      name: 'Adaptive Profiling',
      version: '1.0.0',
      description: 'Updates user preferences with explicit user control.',
    ),
    AiProgramId.neuralCompatibility: AiProgramConfig(
      id: AiProgramId.neuralCompatibility,
      code: 'P03',
      name: 'Neural Compatibility',
      version: '1.0.0',
      description: 'Explainable multi-dimension compatibility calculation.',
    ),
    AiProgramId.behaviourLearning: AiProgramConfig(
      id: AiProgramId.behaviourLearning,
      code: 'P04',
      name: 'Behaviour Learning',
      version: '1.0.0',
      description: 'Consent-based interaction pattern analysis.',
    ),
    AiProgramId.conversationIntelligence: AiProgramConfig(
      id: AiProgramId.conversationIntelligence,
      code: 'P05',
      name: 'Conversation Intelligence',
      version: '1.0.0',
      description:
          'Communication compatibility & user-initiated conversation coaching.',
      requiresExternalLlm: true,
    ),
    AiProgramId.interestGraph: AiProgramConfig(
      id: AiProgramId.interestGraph,
      code: 'P06',
      name: 'Interest Graph',
      version: '1.0.0',
      description: 'Maps shared interests & activity overlap between users.',
    ),
    AiProgramId.smartEngagement: AiProgramConfig(
      id: AiProgramId.smartEngagement,
      code: 'P07',
      name: 'Smart Engagement',
      version: '1.0.0',
      description: 'Non-manipulative, meaningful engagement nudges.',
    ),
    AiProgramId.trustSafetyIntelligence: AiProgramConfig(
      id: AiProgramId.trustSafetyIntelligence,
      code: 'P08',
      name: 'Trust & Safety Intelligence',
      version: '1.0.0',
      description: 'Abuse risk signals & human-reviewed safety escalation.',
      requiresConsent: false,
    ),
    AiProgramId.profileQualityIntelligence: AiProgramConfig(
      id: AiProgramId.profileQualityIntelligence,
      code: 'P09',
      name: 'Profile Quality Intelligence',
      version: '1.0.0',
      description:
          'Evaluates profile completeness, consistency & authenticity.',
    ),
    AiProgramId.preferenceEvolution: AiProgramConfig(
      id: AiProgramId.preferenceEvolution,
      code: 'P10',
      name: 'Preference Evolution',
      version: '1.0.0',
      description: 'Tracks user-controlled preference updates over time.',
    ),
    AiProgramId.aiDiscoveryCurator: AiProgramConfig(
      id: AiProgramId.aiDiscoveryCurator,
      code: 'P11',
      name: 'AI Discovery Curator',
      version: '1.0.0',
      description:
          'Explainable discovery ranking respecting blocks & preferences.',
    ),
    AiProgramId.aiProfileAssistant: AiProgramConfig(
      id: AiProgramId.aiProfileAssistant,
      code: 'P12',
      name: 'AI Profile Assistant',
      version: '1.0.0',
      description: 'Actionable profile improvement suggestions.',
      requiresExternalLlm: true,
    ),
    AiProgramId.userIntelligenceDashboard: AiProgramConfig(
      id: AiProgramId.userIntelligenceDashboard,
      code: 'P13',
      name: 'User Intelligence Dashboard',
      version: '1.0.0',
      description: 'Transparent personal insights & score provenance.',
    ),
    AiProgramId.user360Intelligence: AiProgramConfig(
      id: AiProgramId.user360Intelligence,
      code: 'P14',
      name: 'User 360 Intelligence',
      version: '1.0.0',
      description: 'Permission-controlled unified user context.',
    ),
    AiProgramId.voicePersonalityAssistant: AiProgramConfig(
      id: AiProgramId.voicePersonalityAssistant,
      code: 'P15',
      name: 'Voice Personality Assistant',
      version: '1.0.0',
      description: 'Optional voice-based assistance with explicit consent.',
      requiresExternalLlm: true,
    ),
    AiProgramId.aiDatePlanner: AiProgramConfig(
      id: AiProgramId.aiDatePlanner,
      code: 'P16',
      name: 'AI Date Planner',
      version: '1.0.0',
      description: 'Personalized date planning based on shared interests.',
      requiresExternalLlm: true,
    ),
    AiProgramId.weeklyConnectionChallenges: AiProgramConfig(
      id: AiProgramId.weeklyConnectionChallenges,
      code: 'P17',
      name: 'Weekly Connection Challenges',
      version: '1.0.0',
      description: 'Optional meaningful weekly social prompts.',
    ),
    AiProgramId.aiAdaptiveQuestions: AiProgramConfig(
      id: AiProgramId.aiAdaptiveQuestions,
      code: 'P18',
      name: 'AI Adaptive Questions',
      version: '1.0.0',
      description: 'Contextual onboarding & icebreaker questions.',
    ),
    AiProgramId.socialExperiences: AiProgramConfig(
      id: AiProgramId.socialExperiences,
      code: 'P19',
      name: 'Social Experiences',
      version: '1.0.0',
      description: 'Curated event & experience recommendations.',
    ),
    AiProgramId.personalDataTransparency: AiProgramConfig(
      id: AiProgramId.personalDataTransparency,
      code: 'P20',
      name: 'Personal Data Transparency',
      version: '1.0.0',
      description:
          'Data access, consent management, export & deletion controls.',
      requiresConsent: false,
    ),
  };

  bool _checkRateLimit() {
    final now = DateTime.now();
    while (_recentCalls.isNotEmpty &&
        now.difference(_recentCalls.first).inSeconds >= 60) {
      _recentCalls.removeFirst();
    }
    if (_recentCalls.length >= maxCallsPerMinute) return false;
    _recentCalls.addLast(now);
    return true;
  }

  Future<AiResult<T>> runProgram<T>({
    required AiProgramId programId,
    required Future<AiResult<T>> Function(AiProgramConfig config) handler,
  }) async {
    final config = registry[programId]!;
    if (config.requiresConsent) {
      final granted = await AiConsentManager.instance.hasConsent(programId);
      if (!granted) {
        return AiResult<T>(
          status: AiCapabilityStatus.consentRequired,
          providerId: 'vyom_ai_core',
          programVersion: config.version,
          generatedAt: DateTime.now(),
          explanation: 'User consent is required to run ${config.name}.',
          errorMessage: 'Consent not granted for ${config.code}.',
        );
      }
    }

    if (!_checkRateLimit()) {
      return AiResult<T>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: 'vyom_ai_core',
        programVersion: config.version,
        generatedAt: DateTime.now(),
        explanation: 'Rate limit exceeded ($maxCallsPerMinute/min).',
        errorMessage: 'Please wait a moment before making another AI request.',
      );
    }

    try {
      return await handler(config);
    } catch (e) {
      debugPrint('VyomAiCore error in ${config.code}: $e');
      return AiResult<T>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: 'vyom_ai_core',
        programVersion: config.version,
        generatedAt: DateTime.now(),
        explanation: 'Unhandled error in ${config.name}.',
        errorMessage: e.toString(),
      );
    }
  }
}

/// Central VYOM AI Core — Data Contracts, Program Registry & Provider Interfaces
library;

enum AiProgramId {
  personalityIntelligence,
  adaptiveProfiling,
  neuralCompatibility,
  behaviourLearning,
  conversationIntelligence,
  interestGraph,
  smartEngagement,
  trustSafetyIntelligence,
  profileQualityIntelligence,
  preferenceEvolution,
  aiDiscoveryCurator,
  aiProfileAssistant,
  userIntelligenceDashboard,
  user360Intelligence,
  voicePersonalityAssistant,
  aiDatePlanner,
  weeklyConnectionChallenges,
  aiAdaptiveQuestions,
  socialExperiences,
  personalDataTransparency,
}

enum AiCapabilityStatus {
  active,
  provisional,
  consentRequired,
  blockedProvider,
}

class AiProgramConfig {
  final AiProgramId id;
  final String code;
  final String name;
  final String version;
  final String description;
  final bool requiresConsent;
  final bool requiresExternalLlm;

  const AiProgramConfig({
    required this.id,
    required this.code,
    required this.name,
    required this.version,
    required this.description,
    this.requiresConsent = true,
    this.requiresExternalLlm = false,
  });
}

class AiResult<T> {
  final T? data;
  final String explanation;
  final bool isProvisional;
  final double confidence;
  final AiCapabilityStatus status;
  final String providerId;
  final String programVersion;
  final DateTime generatedAt;
  final String? errorMessage;

  const AiResult({
    this.data,
    required this.explanation,
    this.isProvisional = false,
    this.confidence = 0.0,
    required this.status,
    required this.providerId,
    required this.programVersion,
    required this.generatedAt,
    this.errorMessage,
  });

  bool get isSuccess =>
      status == AiCapabilityStatus.active ||
      status == AiCapabilityStatus.provisional;
}

abstract class AiProvider {
  String get providerId;

  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  });
}

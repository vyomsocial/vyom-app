import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/ai/ai_consent_manager.dart';
import 'package:vyom/core/ai/ai_contracts.dart';
import 'package:vyom/core/ai/ai_providers.dart';
import 'package:vyom/core/ai/vyom_ai_core.dart';
import 'package:vyom/core/ai/vyom_intelligence_programs.dart';
import 'package:vyom/models/profile_model.dart';

class _MockAiProvider implements AiProvider {
  final bool shouldFail;
  _MockAiProvider({this.shouldFail = false});

  @override
  String get providerId => 'mock_ai_provider';

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) async {
    if (shouldFail) {
      return AiResult<String>(
        status: AiCapabilityStatus.blockedProvider,
        providerId: providerId,
        programVersion: programVersion,
        generatedAt: DateTime.now(),
        explanation: 'Provider blocked',
        errorMessage: 'API key missing',
      );
    }
    return AiResult<String>(
      data: 'Thoughtful opener for: $prompt',
      status: AiCapabilityStatus.active,
      providerId: providerId,
      programVersion: programVersion,
      confidence: 0.9,
      explanation: 'Mock provider response',
      generatedAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    VyomAiCore.instance.setProvider(_MockAiProvider());
  });

  test('All 20 intelligence programs are registered in VyomAiCore', () {
    expect(VyomAiCore.registry.length, 20);
    for (final id in AiProgramId.values) {
      expect(VyomAiCore.registry.containsKey(id), isTrue);
    }
  });

  test('P03 Neural Compatibility returns explainable score and provisional when empty', () async {
    const candidate = ProfileModel(
      id: 'c1',
      name: 'Elena',
      age: 26,
      profession: 'Architect',
      location: 'Milan',
      imageUrl: 'https://example.com/a.jpg',
      compatibilityMatch: 90,
      distanceMiles: 2.0,
      archetype: 'introvert',
      tags: ['Architecture', 'Coffee'],
      bio: 'Designing spaces and chasing morning light.',
      whyYouMatch: 'Shared aesthetics',
      zodiac: 'Libra',
      emotionalResonance: 88.0,
    );

    final res = await VyomIntelligencePrograms.instance.computeCompatibility(
      myInterests: ['Architecture', 'Travel'],
      myEnergyType: 'introvert',
      candidate: candidate,
    );
    expect(res.isSuccess, isTrue);
    expect(res.data!.commonInterests, contains('architecture'));
    expect(res.data!.isProvisional, isFalse);

    final emptyRes = await VyomIntelligencePrograms.instance
        .computeCompatibility(myInterests: const [], candidate: candidate);
    expect(emptyRes.data!.isProvisional, isTrue);
    expect(emptyRes.status, AiCapabilityStatus.provisional);
  });

  test('P03 withholds personalized percentages for a single signal', () async {
    const candidate = ProfileModel(
      id: 'c2',
      name: 'Riya',
      age: 28,
      profession: 'Designer',
      location: 'Jaipur',
      imageUrl: '',
      compatibilityMatch: 95,
      distanceMiles: 4,
      tags: ['Design'],
      bio: '',
      whyYouMatch: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    final result = await VyomIntelligencePrograms.instance
        .rankPersonalityMatches(
          myInterests: const ['Design', 'Travel'],
          myEnergyType: null,
          myLoveLanguages: const [],
          candidates: const [candidate],
        );

    expect(result.data!.single.compatibilityMatch, 0);
    expect(result.data!.single.hasPersonalizedMatch, isFalse);
    expect(result.data!.single.whyYouMatch, contains('Provisional comparison'));
    expect(result.isProvisional, isTrue);
  });

  test('P04 Behaviour Learning enforces explicit consent', () async {
    final blocked = await VyomIntelligencePrograms.instance
        .analyzeBehaviourSignals(likesCount: 6, passesCount: 4);
    expect(blocked.status, AiCapabilityStatus.consentRequired);

    await AiConsentManager.instance.setConsent(
      AiProgramId.behaviourLearning,
      true,
    );
    final allowed = await VyomIntelligencePrograms.instance
        .analyzeBehaviourSignals(likesCount: 6, passesCount: 4);
    expect(allowed.isSuccess, isTrue);
    expect(allowed.data!['totalInteractions'], 10);
  });

  test('P08 Trust & Safety flags scam patterns and allows safe text', () async {
    final safe = await VyomIntelligencePrograms.instance.evaluateContentSafety(
      'Hey! Would love to grab coffee at Blue Bottle this Saturday.',
    );
    expect(safe.data, isTrue);

    final unsafe = await VyomIntelligencePrograms.instance
        .evaluateContentSafety('Please send otp and bank transfer now.');
    expect(unsafe.data, isFalse);
  });

  test('P09 Profile Quality accurately scores completeness', () async {
    final res = await VyomIntelligencePrograms.instance.evaluateProfileQuality({
      'full_name': 'Aarav',
      'bio': 'Architect & espresso enthusiast living in Jaipur.',
      'avatar_url': 'https://example.com/p.jpg',
      'tags': 'Architecture Coffee',
      'is_verified': true,
    });
    expect(res.data!.scorePercent, 100);
    expect(res.data!.improvements, isEmpty);
  });

  test('P05 Conversation Intelligence returns blockedProvider when Edge AI unavailable', () async {
    VyomAiCore.instance.setProvider(SupabaseEdgeAiProvider());
    final res = await VyomIntelligencePrograms.instance
        .generateConversationCoach(
          prompt: 'Give me an opener',
          partnerContext: 'Loves jazz',
        );
    expect(res.status, AiCapabilityStatus.blockedProvider);
    expect(res.isSuccess, isFalse);
  });

  test('Conversation Intelligence surfaces provider failures', () async {
    VyomAiCore.instance.setProvider(_MockAiProvider(shouldFail: true));
    final res = await VyomIntelligencePrograms.instance
        .generateConversationCoach(
          prompt: 'Give me an opener',
          partnerContext: 'Loves jazz',
        );

    expect(res.status, AiCapabilityStatus.blockedProvider);
    expect(res.isSuccess, isFalse);
    expect(res.errorMessage, 'API key missing');
  });

  test('P17, P18, P20 return structured outputs', () async {
    final challenges = await VyomIntelligencePrograms.instance
        .getWeeklyChallenges();
    expect(challenges.data!.length, greaterThanOrEqualTo(3));

    final questions = await VyomIntelligencePrograms.instance
        .getAdaptiveQuestions(['Jazz']);
    expect(questions.data!.first, contains('Jazz'));

    final exportRes = await VyomIntelligencePrograms.instance
        .exportPersonalDataSummary();
    expect(exportRes.data!.containsKey('aiConsents'), isTrue);
    expect(exportRes.data!.containsKey('exportedAt'), isTrue);
  });
}

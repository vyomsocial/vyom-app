import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/ai/ai_contracts.dart';
import 'package:vyom/core/ai/vyom_ai_core.dart';
import 'package:vyom/core/services/ai_service.dart';

class _MockAiProvider implements AiProvider {
  @override
  String get providerId => 'test_ai_provider';

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) async {
    return AiResult<String>(
      data: 'Generated: $prompt',
      status: AiCapabilityStatus.active,
      providerId: providerId,
      programVersion: programVersion,
      confidence: 1,
      explanation: 'Generated for test.',
      generatedAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(
      'vyom_ai_consent_conversationIntelligence',
      false,
    );
    await preferences.setBool('vyom_ai_consent_aiProfileAssistant', false);
    VyomAiCore.instance.setProvider(_MockAiProvider());
  });

  test(
    'conversation does not return a scripted response without consent',
    () async {
      await expectLater(
        AiService.instance.askWingman(prompt: 'Suggest an opener'),
        throwsA(
          isA<AiServiceException>().having(
            (error) => error.message,
            'message',
            contains('AI consent is required'),
          ),
        ),
      );
    },
  );

  test(
    'bio rewrite does not return a scripted fallback without consent',
    () async {
      await expectLater(
        AiService.instance.generateBioRewrites('Coffee and city walks'),
        throwsA(isA<AiServiceException>()),
      );
    },
  );

  test('bio rewrite uses the AI provider after explicit consent', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('vyom_ai_consent_aiProfileAssistant', true);

    final rewrites = await AiService.instance.generateBioRewrites('Original');

    expect(rewrites, hasLength(1));
    expect(rewrites.single, contains('Generated:'));
    expect(rewrites.single, contains('"Original"'));
  });
}

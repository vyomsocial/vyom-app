import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/ai/ai_contracts.dart';
import 'package:vyom/core/ai/vyom_ai_core.dart';
import 'package:vyom/core/services/ai_service.dart';

class _FakeAiProvider implements AiProvider {
  _FakeAiProvider(this._handler);

  final Future<AiResult<String>> Function(String prompt, String systemContext)
  _handler;

  @override
  String get providerId => 'fake_ai';

  @override
  Future<AiResult<String>> generateText({
    required String prompt,
    required String systemContext,
    required String programVersion,
  }) => _handler(prompt, systemContext);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'vyom_ai_consent_conversationIntelligence': true,
      'vyom_ai_consent_profileOptimization': true,
    });
  });

  test(
    'AiService.askWingman returns reply on active provider success',
    () async {
      VyomAiCore.instance.setProvider(
        _FakeAiProvider(
          (_, _) async => AiResult<String>(
            data: 'Try opening with a question about their travel photo!',
            status: AiCapabilityStatus.active,
            providerId: 'fake_ai',
            programVersion: '1.0.0',
            explanation: 'Fake AI reply',
            generatedAt: DateTime.now(),
          ),
        ),
      );

      final reply = await AiService.instance.askWingman(
        prompt: 'Give an opener',
      );
      expect(reply, contains('travel photo'));
    },
  );

  test('AiService.askWingman surfaces server error message instead of generic unavailability', () async {
    VyomAiCore.instance.setProvider(
      _FakeAiProvider(
        (_, _) async => AiResult<String>(
          status: AiCapabilityStatus.blockedProvider,
          providerId: 'fake_ai',
          programVersion: '1.0.0',
          explanation: 'Quota reached',
          generatedAt: DateTime.now(),
          errorMessage: 'Daily AI usage limit reached for your plan.',
        ),
      ),
    );

    await expectLater(
      () => AiService.instance.askWingman(prompt: 'Give an opener'),
      throwsA(
        isA<AiServiceException>().having(
          (e) => e.message,
          'message',
          'Daily AI usage limit reached for your plan.',
        ),
      ),
    );
  });
}

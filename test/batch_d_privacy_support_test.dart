import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/ai/ai_consent_manager.dart';
import 'package:vyom/core/ai/ai_contracts.dart';
import 'package:vyom/core/utils/app_logger.dart';
import 'package:vyom/core/utils/password_validator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Batch D Privacy, Support & Travel', () {
    test('AiConsentManager reads default consent values safely', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(
        await AiConsentManager.instance.hasConsent(
          AiProgramId.behaviourLearning,
        ),
        isFalse,
      );
      expect(
        await AiConsentManager.instance.hasConsent(
          AiProgramId.profileQualityIntelligence,
        ),
        isTrue,
      );
    });

    test('Batch D SQL migration defines support_tickets, user_travel_preferences, and check_username_available_v1', () {
      final sql = File(
        'supabase/migrations/202612071004_batch_d_privacy_support_travel.sql',
      ).readAsStringSync();
      expect(sql.contains('read_receipts boolean'), isTrue);
      expect(
        sql.contains('CREATE TABLE IF NOT EXISTS public.support_tickets'),
        isTrue,
      );
      expect(
        sql.contains(
          'CREATE TABLE IF NOT EXISTS public.user_travel_preferences',
        ),
        isTrue,
      );
      expect(
        sql.contains(
          'CREATE OR REPLACE FUNCTION public.check_username_available_v1',
        ),
        isTrue,
      );
    });

    test('AUTH-03: PasswordValidator enforces 8-char minimum on sign-up and preserves sign-in compatibility', () {
      expect(PasswordValidator.validateForSignUp('1234567'), isNotNull);
      expect(PasswordValidator.validateForSignUp('12345678'), isNull);
      expect(PasswordValidator.validateForSignIn(''), isNotNull);
      expect(PasswordValidator.validateForSignIn('123456'), isNull);
    });

    test('SEC-02: AppLogger.redact scrubs Bearer tokens, JWTs, and emails', () {
      const raw =
          'Auth failed for user@example.com with Bearer secretToken123 and eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjMifQ.sig123456';
      final redacted = AppLogger.redact(raw);
      expect(redacted.contains('user@example.com'), isFalse);
      expect(redacted.contains('secretToken123'), isFalse);
      expect(redacted.contains('eyJhbGciOiJIUzI1NiJ9'), isFalse);
    });
  });
}

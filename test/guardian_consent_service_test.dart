import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/guardian_consent_service.dart';

void main() {
  test('guardian consent status accepts only server-authoritative values', () {
    final snapshot = GuardianConsentSnapshot.fromResponse({
      'ok': true,
      'status': 'pending_verification',
      'guardian_email': 'guardian@example.com',
      'can_request': false,
      'has_request': true,
      'cooldown_seconds_remaining': 45,
    });

    expect(snapshot.status, 'pending_verification');
    expect(snapshot.guardianEmail, 'guardian@example.com');
    expect(snapshot.canRequest, isFalse);
    expect(snapshot.hasRequest, isTrue);
    expect(snapshot.cooldownSecondsRemaining, 45);
  });

  test('verified timestamp is parsed without trusting arbitrary status', () {
    final snapshot = GuardianConsentSnapshot.fromResponse({
      'ok': true,
      'status': 'verified',
      'verified_at': '2026-12-18T12:00:00Z',
      'can_request': false,
      'has_request': false,
      'cooldown_seconds_remaining': 0,
    });

    expect(snapshot.status, 'verified');
    expect(snapshot.verifiedAt, DateTime.parse('2026-12-18T12:00:00Z'));
    expect(
      () => GuardianConsentSnapshot.fromResponse({
        'ok': true,
        'status': 'anything_else',
      }),
      throwsStateError,
    );
    expect(
      () => GuardianConsentSnapshot.fromResponse({
        'ok': false,
        'status': 'verified',
      }),
      throwsStateError,
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/call/services/call_duration_policy.dart';

void main() {
  group('CallDurationPolicy', () {
    final acceptedAt = DateTime.utc(2026, 12, 5, 12);

    test('calculates elapsed duration from the accepted timestamp', () {
      expect(
        CallDurationPolicy.elapsedSeconds(
          acceptedAt,
          acceptedAt.add(const Duration(minutes: 2)),
        ),
        120,
      );
    });

    test('caps duration and expires at the three-hour boundary', () {
      final expiresAt = acceptedAt.add(CallDurationPolicy.maximumDuration);

      expect(CallDurationPolicy.elapsedSeconds(acceptedAt, expiresAt), 10800);
      expect(
        CallDurationPolicy.remaining(acceptedAt, expiresAt),
        Duration.zero,
      );
      expect(
        CallDurationPolicy.remaining(
          acceptedAt,
          expiresAt.add(const Duration(minutes: 10)),
        ),
        Duration.zero,
      );
    });
  });
}

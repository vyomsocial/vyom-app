import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/utils/adult_eligibility.dart';

void main() {
  group('AdultEligibility', () {
    test('accepts the exact 18th birthday and rejects the day before', () {
      final today = DateTime(2026, 12, 9);

      expect(AdultEligibility.ageOn(DateTime(2008, 12, 9), asOf: today), 18);
      expect(
        AdultEligibility.isAdult(DateTime(2008, 12, 9), asOf: today),
        isTrue,
      );
      expect(AdultEligibility.ageOn(DateTime(2008, 12, 10), asOf: today), 17);
      expect(
        AdultEligibility.isAdult(DateTime(2008, 12, 10), asOf: today),
        isFalse,
      );
    });

    test('allows social eligibility from age 13 but dating only from 18', () {
      final today = DateTime(2026, 12, 9);

      expect(
        AdultEligibility.isEligibleMember(DateTime(2013, 12, 9), asOf: today),
        isTrue,
      );
      expect(
        AdultEligibility.isEligibleMember(DateTime(2013, 12, 10), asOf: today),
        isFalse,
      );
      expect(
        AdultEligibility.isAdult(DateTime(2009, 12, 9), asOf: today),
        isFalse,
      );
      expect(
        AdultEligibility.isAdult(DateTime(2008, 12, 9), asOf: today),
        isTrue,
      );
    });

    test('rejects missing, future, and implausibly old birth dates', () {
      final asOf = DateTime(2026, 12, 9);

      expect(AdultEligibility.ageOn(null, asOf: asOf), isNull);
      expect(AdultEligibility.ageOn(DateTime(2027, 1, 1), asOf: asOf), isNull);
      expect(AdultEligibility.ageOn(DateTime(1890, 1, 1), asOf: asOf), isNull);
    });

    test('only backend-verified guardian consent unlocks teen status', () {
      expect(
        AdultEligibility.guardianConsentState('pending_verification'),
        GuardianConsentState.pending,
      );
      expect(
        AdultEligibility.guardianConsentState('verified'),
        GuardianConsentState.verified,
      );
      expect(
        AdultEligibility.guardianConsentState('declined'),
        GuardianConsentState.declined,
      );
      expect(
        AdultEligibility.guardianConsentState('revoked'),
        GuardianConsentState.revoked,
      );
      expect(
        AdultEligibility.guardianConsentState('not_required'),
        GuardianConsentState.unavailable,
      );
    });

    test('computes the latest eligible DOB exactly across leap years', () {
      expect(
        AdultEligibility.latestAdultBirthDate(asOf: DateTime(2026, 2, 28)),
        DateTime(2008, 2, 28),
      );
      expect(
        AdultEligibility.latestAdultBirthDate(asOf: DateTime(2024, 2, 29)),
        DateTime(2006, 2, 28),
      );
      expect(
        AdultEligibility.isAdult(
          DateTime(2006, 2, 28),
          asOf: DateTime(2024, 2, 29),
        ),
        isTrue,
      );
    });
  });
}

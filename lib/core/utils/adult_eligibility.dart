/// Age-eligibility helpers for VYOM's 12+ platform with Teen Mode (12-17)
/// and Adult Mode (18+).
///
/// This is a UX guard only. Server authorization (`verify_my_dob_v2` & RLS)
/// independently validates the private date of birth; client values are never
/// trusted as proof.
enum VyomAgeTier { under12, teen12To17, adult18Plus }

enum GuardianConsentState { pending, verified, declined, revoked, unavailable }

abstract final class AdultEligibility {
  static const int minEligibleAge = 12;
  static const int adultAge = 18;

  static int? ageOn(DateTime? dateOfBirth, {DateTime? asOf}) {
    if (dateOfBirth == null) return null;

    final today = asOf ?? DateTime.now();
    final birthDate = DateTime(
      dateOfBirth.year,
      dateOfBirth.month,
      dateOfBirth.day,
    );
    final currentDate = DateTime(today.year, today.month, today.day);
    if (birthDate.isAfter(currentDate)) return null;

    var age = currentDate.year - birthDate.year;
    if (currentDate.month < birthDate.month ||
        (currentDate.month == birthDate.month &&
            currentDate.day < birthDate.day)) {
      age--;
    }
    if (age < 0 || age > 120) return null;
    return age;
  }

  static VyomAgeTier? tierOn(DateTime? dateOfBirth, {DateTime? asOf}) {
    final age = ageOn(dateOfBirth, asOf: asOf);
    if (age == null) return null;
    if (age < minEligibleAge) return VyomAgeTier.under12;
    if (age < adultAge) return VyomAgeTier.teen12To17;
    return VyomAgeTier.adult18Plus;
  }

  /// True for all eligible VYOM members (12+).
  static bool isEligibleMember(DateTime? dateOfBirth, {DateTime? asOf}) =>
      (ageOn(dateOfBirth, asOf: asOf) ?? 0) >= minEligibleAge;

  /// True for safeguarded Teen Mode accounts (12-17).
  static bool isTeen(DateTime? dateOfBirth, {DateTime? asOf}) {
    final age = ageOn(dateOfBirth, asOf: asOf);
    return age != null && age >= minEligibleAge && age < adultAge;
  }

  /// True only for adult accounts (18+) eligible for dating/romantic features.
  static bool isAdult(DateTime? dateOfBirth, {DateTime? asOf}) =>
      (ageOn(dateOfBirth, asOf: asOf) ?? 0) >= adultAge;

  static GuardianConsentState guardianConsentState(String? status) {
    switch (status?.trim().toLowerCase()) {
      case 'pending_verification':
        return GuardianConsentState.pending;
      case 'verified':
        return GuardianConsentState.verified;
      case 'declined':
        return GuardianConsentState.declined;
      case 'revoked':
        return GuardianConsentState.revoked;
      default:
        return GuardianConsentState.unavailable;
    }
  }

  /// Latest selectable birth date that is at least 12 on [asOf].
  static DateTime latestEligibleBirthDate({DateTime? asOf}) {
    final today = asOf ?? DateTime.now();
    final year = today.year - minEligibleAge;
    final lastDayOfMonth = DateTime(year, today.month + 1, 0).day;
    final day = today.day > lastDayOfMonth ? lastDayOfMonth : today.day;
    return DateTime(year, today.month, day);
  }

  /// Latest selectable birth date that is at least 18 on [asOf].
  static DateTime latestAdultBirthDate({DateTime? asOf}) {
    final today = asOf ?? DateTime.now();
    final year = today.year - adultAge;
    final lastDayOfMonth = DateTime(year, today.month + 1, 0).day;
    final day = today.day > lastDayOfMonth ? lastDayOfMonth : today.day;
    return DateTime(year, today.month, day);
  }
}

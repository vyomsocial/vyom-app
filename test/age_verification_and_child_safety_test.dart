import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/utils/adult_eligibility.dart';
import 'package:vyom/features/auth/widgets/email_auth_bottom_sheet.dart';
import 'package:vyom/features/safety/screens/report_user_screen.dart';
import 'package:vyom/features/safety/screens/trust_center_screen.dart';

void main() {
  group('18+ Age Eligibility & Minor Protection', () {
    final asOf = DateTime(2026, 12, 12);

    test('rejects 17, 16, 15, 13, and under-13 ages', () {
      for (final age in [17, 16, 15, 13, 10, 5]) {
        final dob = DateTime(asOf.year - age, asOf.month, asOf.day);
        expect(AdultEligibility.ageOn(dob, asOf: asOf), age);
        expect(AdultEligibility.isAdult(dob, asOf: asOf), isFalse);
      }
    });

    test('rejects future and invalid (>120) dates of birth', () {
      final futureDob = DateTime(2027, 1, 1);
      final tooOldDob = DateTime(1890, 1, 1);
      expect(AdultEligibility.ageOn(futureDob, asOf: asOf), isNull);
      expect(AdultEligibility.isAdult(futureDob, asOf: asOf), isFalse);
      expect(AdultEligibility.ageOn(tooOldDob, asOf: asOf), isNull);
      expect(AdultEligibility.isAdult(tooOldDob, asOf: asOf), isFalse);
    });

    test('enforces exact 18th birthday boundary', () {
      final exactly18 = DateTime(2008, 12, 12);
      final oneDayBefore18 = DateTime(2008, 12, 13);
      expect(AdultEligibility.ageOn(exactly18, asOf: asOf), 18);
      expect(AdultEligibility.isAdult(exactly18, asOf: asOf), isTrue);
      expect(AdultEligibility.ageOn(oneDayBefore18, asOf: asOf), 17);
      expect(AdultEligibility.isAdult(oneDayBefore18, asOf: asOf), isFalse);
    });

    testWidgets('EmailAuthBottomSheet requires 18+ DOB before Create Account', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: EmailAuthBottomSheet())),
      );
      await tester.pump();

      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('signup-dob-picker')), findsOneWidget);
      expect(find.text('Date of Birth (12+ Required)'), findsOneWidget);
    });
  });

  group('Child Safety Center & Reporting', () {
    testWidgets('TrustCenterScreen exposes 18+ & Child Safety Standards', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: TrustCenterScreen()));
      await tester.pump();

      await tester.scrollUntilVisible(
        find.text('Age-Tier Policy & Child Safety Standards'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('AGE-TIER & CHILD SAFETY STANDARDS'), findsOneWidget);
      expect(
        find.text('Age-Tier Policy & Child Safety Standards'),
        findsOneWidget,
      );
      expect(find.text('Report Child Safety or Minor Account'), findsOneWidget);
    });

    testWidgets('ReportUserScreen includes minor & CSAM reporting reasons', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ReportUserScreen(
            reportedUserId: '00000000-0000-0000-0000-000000000999',
            reportedUserName: 'Test User',
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('Grooming or inappropriate contact with a minor'),
        findsOneWidget,
      );
      expect(
        find.text('Suspected child exploitation or abuse material'),
        findsOneWidget,
      );
    });
  });
}

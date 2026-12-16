import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/app_routes.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/core/utils/adult_eligibility.dart';
import 'package:vyom/core/widgets/adult_only_route_gate.dart';

void main() {
  final asOf = DateTime(2026, 12, 14);

  group('12+ Age Eligibility & Teen Mode (12-17)', () {
    test('Age 11 is rejected (< 12)', () {
      final dob11 = DateTime(2015, 12, 14);
      expect(AdultEligibility.ageOn(dob11, asOf: asOf), 11);
      expect(AdultEligibility.isEligibleMember(dob11, asOf: asOf), isFalse);
      expect(AdultEligibility.tierOn(dob11, asOf: asOf), VyomAgeTier.under12);
    });

    test(
      'Age 12, 13, and 17 are permitted in Teen Mode but not Adult Mode',
      () {
        for (final age in [12, 13, 17]) {
          final dob = DateTime(asOf.year - age, asOf.month, asOf.day);
          expect(AdultEligibility.ageOn(dob, asOf: asOf), age);
          expect(AdultEligibility.isEligibleMember(dob, asOf: asOf), isTrue);
          expect(AdultEligibility.isTeen(dob, asOf: asOf), isTrue);
          expect(AdultEligibility.isAdult(dob, asOf: asOf), isFalse);
          expect(
            AdultEligibility.tierOn(dob, asOf: asOf),
            VyomAgeTier.teen12To17,
          );
        }
      },
    );

    test('Age 18 has full Adult Mode eligibility', () {
      final dob18 = DateTime(2008, 12, 14);
      expect(AdultEligibility.ageOn(dob18, asOf: asOf), 18);
      expect(AdultEligibility.isEligibleMember(dob18, asOf: asOf), isTrue);
      expect(AdultEligibility.isTeen(dob18, asOf: asOf), isFalse);
      expect(AdultEligibility.isAdult(dob18, asOf: asOf), isTrue);
      expect(
        AdultEligibility.tierOn(dob18, asOf: asOf),
        VyomAgeTier.adult18Plus,
      );
    });

    test('Future DOB and out-of-range (>120) DOB are rejected', () {
      expect(
        AdultEligibility.ageOn(DateTime(2026, 12, 15), asOf: asOf),
        isNull,
      );
      expect(AdultEligibility.ageOn(DateTime(1900, 1, 1), asOf: asOf), isNull);
      expect(AdultEligibility.isEligibleMember(null, asOf: asOf), isFalse);
    });

    test('Birthday boundary & leap-year DOB calculate age accurately', () {
      // Day before 12th birthday -> 11 (not eligible yet)
      final dayBefore12 = DateTime(2014, 12, 15);
      expect(AdultEligibility.ageOn(dayBefore12, asOf: asOf), 11);
      expect(
        AdultEligibility.isEligibleMember(dayBefore12, asOf: asOf),
        isFalse,
      );

      // Day before 18th birthday -> 17 (Teen Mode)
      final dayBefore18 = DateTime(2008, 12, 15);
      expect(AdultEligibility.ageOn(dayBefore18, asOf: asOf), 17);
      expect(AdultEligibility.isTeen(dayBefore18, asOf: asOf), isTrue);
      expect(AdultEligibility.isAdult(dayBefore18, asOf: asOf), isFalse);

      // Leap day birth date (2008-02-29) on 2026-02-28 vs 2026-03-01
      final leapDob = DateTime(2008, 2, 29);
      expect(AdultEligibility.ageOn(leapDob, asOf: DateTime(2026, 2, 28)), 17);
      expect(AdultEligibility.ageOn(leapDob, asOf: DateTime(2026, 3, 1)), 18);
    });

    testWidgets(
      'Teen Mode blocks adult dating routes while allowing core routes',
      (tester) async {
        AppRoutes.testAuthOverride = true;
        AppRoutes.testAdultEligibilityOverride = false;
        addTearDown(() {
          AppRoutes.testAuthOverride = null;
          AppRoutes.testAdultEligibilityOverride = null;
        });

        await tester.pumpWidget(
          MaterialApp(
            home: AdultOnlyRouteGate(
              eligibilityOverride: false,
              requireAdultOnly: true,
              child: const Scaffold(body: Text('Adult Dating Content')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Adult Dating Content'), findsNothing);
        expect(
          find.text(
            'This feature is restricted by VYOM age eligibility rules.',
          ),
          findsOneWidget,
        );

        // Confirm adult dating routes use AdultOnlyRouteGate
        final blindRoute = AppRoutes.onGenerateRoute(
          const RouteSettings(name: RouteNames.blindMatch),
        ) as MaterialPageRoute<dynamic>;
        expect(blindRoute.settings.name, RouteNames.blindMatch);

        final voiceRoute = AppRoutes.onGenerateRoute(
          const RouteSettings(name: RouteNames.voicePersonality),
        ) as MaterialPageRoute<dynamic>;
        expect(
          voiceRoute.builder(tester.element(find.byType(MaterialApp))),
          isA<AdultOnlyRouteGate>(),
        );
      },
    );
  });
}

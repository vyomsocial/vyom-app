import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/ai/compatibility_match_service.dart';
import 'package:vyom/features/soulmatch/screens/chemistry_radar_screen.dart';
import 'package:vyom/features/soulmatch/services/chemistry_quiz_service.dart';
import 'package:vyom/features/soulmatch/services/soulmatch_preferences.dart';
import 'package:vyom/models/profile_model.dart';
import 'package:vyom/models/relationship_preferences_model.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ChemistryQuizService', () {
    test('persists answers separately for each user', () async {
      const answers = [5, 4, 3, 2, 1];

      await ChemistryQuizService.saveAnswers('user-a', answers);

      expect(await ChemistryQuizService.loadAnswers('user-a'), answers);
      expect(
        await ChemistryQuizService.loadAnswers('user-b'),
        List<int?>.filled(ChemistryQuizService.dimensions.length, null),
      );
      expect(ChemistryQuizService.isComplete(answers), isTrue);
    });

    test(
      'preserves partial answers without marking the quiz complete',
      () async {
        const answers = [5, 3, null, null, null];

        await ChemistryQuizService.saveAnswers('user-a', answers);

        expect(await ChemistryQuizService.loadAnswers('user-a'), answers);
        expect(ChemistryQuizService.isComplete(answers), isFalse);
      },
    );
  });

  group('SoulMatchPreferences', () {
    test('persists and applies score and verification filters', () async {
      const preferences = SoulMatchPreferences(
        minimumScore: 85,
        verifiedOnly: true,
      );
      await preferences.save();
      final loaded = await SoulMatchPreferences.load();

      expect(
        loaded
            .filter([
              _profile(
                id: 'qualified',
                score: 94,
                verified: true,
                hasPersonalizedMatch: true,
              ),
              _profile(
                id: 'low-score',
                score: 82,
                verified: true,
                hasPersonalizedMatch: true,
              ),
              _profile(
                id: 'unverified',
                score: 96,
                verified: false,
                hasPersonalizedMatch: true,
              ),
              _profile(id: 'unscored', score: 0, verified: true),
            ])
            .map((profile) => profile.id),
        ['qualified'],
      );
    });

    test(
      'relationship preferences exclude out-of-range and non-selected genders',
      () {
        const preferences = RelationshipPreferences(
          userId: 'user-a',
          preferredAgeMin: 25,
          preferredAgeMax: 35,
          preferredGenders: ['Women'],
        );

        final matches =
            CompatibilityMatchService.filterByRelationshipPreferences([
              _profile(
                id: 'woman',
                score: 0,
                verified: false,
                age: 29,
                gender: 'female',
              ),
              _profile(
                id: 'man',
                score: 0,
                verified: false,
                age: 29,
                gender: 'Man',
              ),
              _profile(
                id: 'too-young',
                score: 0,
                verified: false,
                age: 20,
                gender: 'Woman',
              ),
              _profile(
                id: 'unknown-age',
                score: 0,
                verified: false,
                age: 29,
                gender: 'Woman',
                hasKnownAge: false,
              ),
              _profile(
                id: 'unknown-gender',
                score: 0,
                verified: false,
                age: 29,
              ),
            ], preferences);

        expect(matches.map((profile) => profile.id), ['woman']);
      },
    );

    test('keeps unscored profiles visible when no score threshold is set', () {
      const preferences = SoulMatchPreferences();

      expect(
        preferences
            .filter([_profile(id: 'unscored', score: 0, verified: false)])
            .map((profile) => profile.id),
        ['unscored'],
      );
    });
  });

  testWidgets('chemistry radar shows a quiz prompt when no answers exist', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ChemistryRadarScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Build your chemistry profile'), findsOneWidget);
    expect(find.text('Take Chemistry Quiz'), findsOneWidget);
  });
}

ProfileModel _profile({
  required String id,
  required double score,
  required bool verified,
  int age = 25,
  String? gender,
  bool hasKnownAge = true,
  bool hasPersonalizedMatch = false,
}) {
  return ProfileModel(
    id: id,
    name: id,
    age: age,
    profession: 'Member',
    location: 'Local',
    imageUrl: '',
    compatibilityMatch: score,
    distanceMiles: 0,
    gender: gender,
    hasKnownAge: hasKnownAge,
    isVerified: verified,
    hasPersonalizedMatch: hasPersonalizedMatch,
    tags: const [],
    whyYouMatch: '',
    bio: '',
    zodiac: '',
    emotionalResonance: 0,
  );
}

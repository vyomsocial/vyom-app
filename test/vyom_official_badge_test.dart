import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/widgets/brand/vyom_verification_badge.dart';
import 'package:vyom/features/discover/widgets/featured_profile_card.dart';
import 'package:vyom/models/profile_model.dart';

void main() {
  test('Premium membership does not count as identity verification', () {
    const premiumMember = ProfileModel(
      id: 'premium-member',
      name: 'Premium Member',
      age: 30,
      profession: 'Member',
      location: 'India',
      imageUrl: '',
      compatibilityMatch: 0,
      distanceMiles: 0,
      isPremium: true,
      tags: [],
      whyYouMatch: '',
      bio: '',
      zodiac: '',
      emotionalResonance: 0,
    );

    expect(premiumMember.hasGoldBadge, isTrue);
    expect(premiumMember.hasVerifiedBadge, isFalse);
  });

  testWidgets(
    'VyomVerificationBadge renders official gold pill when official',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VyomVerificationBadge(
              isVerified: true,
              isOfficial: true,
              showOfficialLabel: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.text('VYOM OFFICIAL'), findsOneWidget);
    },
  );

  testWidgets(
    'VyomVerificationBadge hides when neither verified nor official',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VyomVerificationBadge(isVerified: false, isOfficial: false),
          ),
        ),
      );

      expect(find.byIcon(Icons.verified_rounded), findsNothing);
      expect(find.text('VYOM OFFICIAL'), findsNothing);
    },
  );

  testWidgets(
    'Premium membership does not render an identity verification check',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VyomVerificationBadge(
              isVerified: false,
              isPremium: true,
              showOfficialLabel: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.verified_rounded), findsNothing);
      expect(find.text('VYOM PREMIUM'), findsOneWidget);
    },
  );

  testWidgets(
    'FeaturedProfileCard displays VYOM OFFICIAL badge for official profile',
    (tester) async {
      const officialProfile = ProfileModel(
        id: '731fcca8-f028-4279-a502-f63182a2972f',
        name: 'Vyom',
        age: 26,
        profession: 'Official Platform',
        location: 'India',
        imageUrl: '',
        compatibilityMatch: 0.99,
        distanceMiles: 0.5,
        isVerified: true,
        isOfficial: true,
        tags: ['Official', 'VYOM'],
        whyYouMatch: 'Official VYOM Team account.',
        bio: 'Official VYOM profile.',
        zodiac: 'Leo',
        emotionalResonance: 0.99,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FeaturedProfileCard(
                profile: officialProfile,
                onPass: () {},
                onLike: () {},
                onSuperLike: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('VYOM OFFICIAL'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    },
  );
}

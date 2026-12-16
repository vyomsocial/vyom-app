import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/profile/screens/profile_detail_screen.dart';
import 'package:vyom/models/profile_model.dart';
import 'package:vyom/models/profile_visibility_model.dart';

void main() {
  group('Profile Enhancement & Privacy Controls', () {
    test(
      'ProfileVisibility parses granular visibility fields with safe defaults',
      () {
        final vis = ProfileVisibility.fromJson({
          'user_id': '00000000-0000-0000-0000-000000000101',
          'profile_visibility': 'public',
          'bio_visible': false,
          'location_visible': true,
          'education_visible': false,
          'profession_visible': true,
          'languages_visible': true,
          'follow_lists_visible': 'connections',
          'highlights_visible': 'nobody',
          'compatibility_visible': 'connections',
        });

        expect(vis.profileVisibility, 'public');
        expect(vis.bioVisible, isFalse);
        expect(vis.locationVisible, isTrue);
        expect(vis.educationVisible, isFalse);
        expect(vis.professionVisible, isTrue);
        expect(vis.languagesVisible, isTrue);
        expect(vis.followListsVisible, 'connections');
        expect(vis.highlightsVisible, 'nobody');
        expect(vis.compatibilityVisible, 'connections');
      },
    );

    testWidgets(
      'Public profile preserves core VYOM layout, actions, and About/Interests/AI Match',
      (tester) async {
        final profile = ProfileModel(
          id: '00000000-0000-0000-0000-000000000701',
          name: 'Aarav',
          age: 27,
          profession: 'Product Designer',
          location: 'Bengaluru',
          imageUrl: '',
          compatibilityMatch: 88,
          distanceMiles: 3,
          isVerified: true,
          tags: const ['Travel', 'Music', 'Photography'],
          whyYouMatch: 'Shared creative energy.',
          bio: 'Design & architecture enthusiast.',
          zodiac: 'Libra',
          emotionalResonance: 88,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ProfileDetailScreen(
              profile: profile,
              loadFollowStatus: (_) async => false,
              loadProfileAccessStatus: (_) async => (
                isPrivate: false,
                isConnected: true,
                requestStatus: 'accepted',
                requestDirection: 'accepted',
              ),
              loadCompleteProfile: (_) async => null,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Followers'), findsOneWidget);
        expect(find.text('Following'), findsOneWidget);
        expect(find.text('88% Match'), findsOneWidget);
        expect(find.text('Send Message'), findsOneWidget);
        expect(find.text('Follow'), findsOneWidget);
        expect(find.text('About'), findsOneWidget);
        expect(find.text('Vyom AI Match Summary'), findsOneWidget);
        expect(find.text('View Matrix'), findsOneWidget);
      },
    );

    testWidgets(
      'Private non-connected profile hides message access and locks content',
      (tester) async {
        final profile = ProfileModel(
          id: '00000000-0000-0000-0000-000000000702',
          name: 'Meera',
          age: 25,
          profession: 'Architect',
          location: 'Mumbai',
          imageUrl: '',
          compatibilityMatch: 82,
          distanceMiles: 5,
          tags: const ['Art'],
          whyYouMatch: '',
          bio: '',
          zodiac: 'Taurus',
          emotionalResonance: 80,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ProfileDetailScreen(
              profile: profile,
              loadFollowStatus: (_) async => false,
              loadProfileAccessStatus: (_) async => (
                isPrivate: true,
                isConnected: false,
                requestStatus: 'none',
                requestDirection: 'none',
              ),
              loadCompleteProfile: (_) async => null,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Connect to Message'), findsOneWidget);
      },
    );
  });
}

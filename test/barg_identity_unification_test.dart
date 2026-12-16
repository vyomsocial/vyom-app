import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/database_service.dart';
import 'package:vyom/features/profile/screens/profile_detail_screen.dart';
import 'package:vyom/models/profile_model.dart';

void main() {
  group('BARG to VYOM identity unification', () {
    test('bargProfileToModel uses canonical VYOM UUID when linked', () {
      const canonicalId = '1e5e010f-2caa-4cff-878d-d27e48c8c735';
      final model = DatabaseService.bargProfileToModel({
        'barg_id': '79f8cc66-bee4-4ee5-8166-31c8ba116024',
        '_canonical_profile_id': canonicalId,
        'barg_username': 'bisnoi_mani',
        'barg_full_name': 'Bisnoi Mani',
        'barg_biography': 'Original bio',
        'barg_is_verified': true,
        'barg_followers_count': 42,
        'barg_follows_count': 15,
      });

      expect(model.id, canonicalId);
      expect(DatabaseService.instance.isFollowableUserId(model.id), isTrue);
      expect(model.name, 'Bisnoi Mani');
      expect(model.profession, '@bisnoi_mani');
      expect(model.bio, 'Original bio');
      expect(model.isVerified, isTrue);
      expect(model.followersCount, 42);
      expect(model.followingCount, 15);
      expect(model.tags, isNot(contains('BARG')));
    });

    testWidgets(
      'ProfileDetailScreen displays standard Followers and Following for unified BARG user',
      (tester) async {
        const canonicalId = '1e5e010f-2caa-4cff-878d-d27e48c8c735';
        final profile = ProfileModel(
          id: canonicalId,
          name: 'Bisnoi Mani',
          age: 26,
          profession: '@bisnoi_mani',
          location: 'Mumbai',
          imageUrl: '',
          compatibilityMatch: 84,
          distanceMiles: 2,
          isVerified: true,
          tags: const ['Travel', 'Music'],
          whyYouMatch: 'Shared interests',
          bio: 'Original creator bio',
          zodiac: '',
          emotionalResonance: 0,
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
        expect(find.textContaining('BARG'), findsNothing);
        expect(find.byTooltip('Tap to view followers'), findsOneWidget);
        expect(find.byTooltip('Tap to view following'), findsOneWidget);
      },
    );
  });
}

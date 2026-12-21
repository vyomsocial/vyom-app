import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/profile/screens/profile_media_detail_screen.dart';
import 'package:vyom/features/vibe/screens/vibe_screen.dart';
import 'package:vyom/models/profile_media_item.dart';

void main() {
  testWidgets(
    'Twitter-style scrollable text posts feed shows author, text, actions, and next post',
    (tester) async {
      final posts = [
        const ProfileMediaItem(
          id: 'p1',
          ownerId: 'u1',
          ownerName: 'Aarav',
          caption: 'First text-only post from Aarav',
        ),
        const ProfileMediaItem(
          id: 'p2',
          ownerId: 'u1',
          ownerName: 'Aarav',
          caption: 'Second text-only post from Aarav',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileMediaDetailScreen(
            item: posts.first,
            items: posts,
            initialIndex: 0,
            ownerUsername: 'aarav',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Aarav • Posts'), findsOneWidget);
      expect(find.text('First text-only post from Aarav'), findsOneWidget);
      expect(find.text('Second text-only post from Aarav'), findsOneWidget);
      expect(find.text('@aarav'), findsNWidgets(2));
      expect(find.byIcon(Icons.favorite_border), findsNWidgets(2));
      expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.bookmark_border_rounded), findsNWidgets(2));
    },
  );

  testWidgets(
    'Instagram-style scrollable Photos feed opens at tapped photo and scrolls to next',
    (tester) async {
      final photos = [
        const ProfileMediaItem(
          id: 'ph0',
          ownerId: 'u1',
          ownerName: 'Meera',
          caption: 'Zero photo',
          imageUrl: 'https://example.com/0.jpg',
        ),
        const ProfileMediaItem(
          id: 'ph1',
          ownerId: 'u1',
          ownerName: 'Meera',
          caption: 'Tapped sunset photo',
          imageUrl: 'https://example.com/1.jpg',
        ),
        const ProfileMediaItem(
          id: 'ph2',
          ownerId: 'u1',
          ownerName: 'Meera',
          caption: 'Next mountain photo',
          imageUrl: 'https://example.com/2.jpg',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: ProfileMediaDetailScreen(
            item: photos[1],
            items: photos,
            initialIndex: 1,
            ownerUsername: 'meera',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Meera • Photos'), findsOneWidget);
      expect(find.text('Zero photo', findRichText: true), findsNothing);
      expect(
        find.textContaining('Tapped sunset photo', findRichText: true),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();
      expect(
        find.textContaining('Next mountain photo', findRichText: true),
        findsOneWidget,
      );
    },
  );

  testWidgets('Scoped VibeScreen opens user Vibe videos at selected index', (
    tester,
  ) async {
    final userVibes = [
      VibeItem(
        id: 'v1',
        userName: 'Kabir',
        age: 26,
        creatorId: 'u2',
        profession: 'Photographer',
        location: 'Mumbai',
        compatibility: 88,
        prompt: 'First vibe video',
        audioTrack: 'Original Audio',
        avatarUrl: '',
        likes: 10,
        comments: 2,
        fallbackColor: Colors.blue,
      ),
      VibeItem(
        id: 'v2',
        userName: 'Kabir',
        age: 26,
        creatorId: 'u2',
        profession: 'Photographer',
        location: 'Mumbai',
        compatibility: 88,
        prompt: 'Second vibe video',
        audioTrack: 'Original Audio',
        avatarUrl: '',
        likes: 14,
        comments: 3,
        fallbackColor: Colors.blue,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: VibeScreen(
          isTabActive: true,
          initialUserVibes: userVibes,
          initialIndex: 1,
          scopedUserName: 'Kabir',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Kabir • Vibes'), findsOneWidget);
    expect(find.text('Second vibe video'), findsOneWidget);
  });
}

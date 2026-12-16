import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/storage_media_service.dart';
import 'package:vyom/features/community/models/community_feed_post_model.dart';
import 'package:vyom/features/community/screens/circle_detail_screen.dart';
import 'package:vyom/features/community/screens/create_post_screen.dart';
import 'package:vyom/features/community/widgets/community_hero_section.dart';

void main() {
  group('Community UI & Media Upload fixes', () {
    testWidgets(
      'CommunityHeroSection renders compactly with Explore and Create Circle CTAs',
      (tester) async {
        var explored = false;
        var created = false;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: CommunityHeroSection(
                  onExploreTap: () => explored = true,
                  onCreateTap: () => created = true,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final heroBox = tester.renderObject<RenderBox>(
          find.byKey(const ValueKey('community-hero')),
        );
        expect(heroBox.size.height, lessThan(210));
        expect(find.text('Explore Circles'), findsOneWidget);
        expect(find.text('Create Circle'), findsOneWidget);

        await tester.tap(find.text('Explore Circles'));
        await tester.tap(find.text('Create Circle'));
        expect(explored, isTrue);
        expect(created, isTrue);
      },
    );

    testWidgets(
      'CreatePostScreen exposes Circle destination, Create Circle CTA, and media pickers',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: CreatePostScreen(destination: PostPublishDestination.circle),
          ),
        );
        await tester.pump();

        expect(find.text('Create Circle'), findsOneWidget);
        expect(find.text('Photo'), findsOneWidget);
        expect(find.text('Camera'), findsOneWidget);
        expect(find.text('Video'), findsOneWidget);
      },
    );

    testWidgets('CircleDetailScreen renders without overflow', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CircleDetailScreen(
            circleName: 'Design Circle',
            category: 'ART',
            description: 'Minimalist architecture and design.',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Design Circle'), findsWidgets);
      expect(find.text('New Discussion'), findsOneWidget);
    });

    test('CommunityFeedPostModel reads media_object_key from live DB rows', () {
      final post = CommunityFeedPostModel.fromDatabaseRow({
        'id': 'post-1',
        'author_name': 'Invore',
        'circle_name': 'Vyom World',
        'title': 'Hi Everyone',
        'content': 'Hi World',
        'media_object_key': 'vyom-private://photos/user-1/img.png',
        'media_type': 'image',
      });

      expect(post.mediaUrl, 'vyom-private://photos/user-1/img.png');
      expect(post.mediaType, 'image');
      expect(post.postType, PostType.image);
    });

    test(
      'StorageMediaService validates PNG image bytes for community posts',
      () {
        final pngBytes = Uint8List.fromList([
          0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
          0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        ]);
        final result = StorageMediaService.validateMedia(
          bytes: pngBytes,
          bucket: 'photos',
          rawPathOrExt: 'photo.png',
          fallbackKind: MediaKind.image,
        );
        expect(result.isValid, isTrue);
        expect(result.mimeType, 'image/png');
      },
    );
  });
}

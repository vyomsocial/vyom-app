import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/utils/post_timestamp_formatter.dart';
import 'package:vyom/core/widgets/images/vyom_network_image.dart';
import 'package:vyom/features/explore/utils/community_post_media_reference.dart';
import 'package:vyom/features/profile/screens/profile_media_detail_screen.dart';
import 'package:vyom/models/profile_media_item.dart';

void main() {
  group('PostTimestampFormatter — UTC to local & relative/absolute rules', () {
    test('formats recent UTC timestamps as relative labels', () {
      final now = DateTime.utc(2026, 12, 21, 12, 0);
      expect(
        PostTimestampFormatter.formatRelative(
          now.subtract(const Duration(seconds: 20)).toIso8601String(),
          now: now,
        ),
        'Just now',
      );
      expect(
        PostTimestampFormatter.formatRelative(
          now.subtract(const Duration(minutes: 5)).toIso8601String(),
          now: now,
        ),
        '5m ago',
      );
      expect(
        PostTimestampFormatter.formatRelative(
          now.subtract(const Duration(hours: 2)).toIso8601String(),
          now: now,
        ),
        '2h ago',
      );
      expect(
        PostTimestampFormatter.formatRelative(
          now.subtract(const Duration(days: 1)).toIso8601String(),
          now: now,
        ),
        'Yesterday',
      );
      expect(
        PostTimestampFormatter.formatRelative(
          now.subtract(const Duration(days: 3)).toIso8601String(),
          now: now,
        ),
        '3d ago',
      );
    });

    test('formats older posts (>=7 days) as readable absolute date', () {
      final now = DateTime.utc(2026, 12, 30, 12, 0);
      final older = DateTime.utc(2026, 12, 21, 8, 30).toIso8601String();
      expect(
        PostTimestampFormatter.formatRelative(older, now: now),
        '21 Dec 2026',
      );
    });

    test('handles null/empty legacy timestamps without inventing a date', () {
      expect(PostTimestampFormatter.formatRelative(null), '');
      expect(PostTimestampFormatter.formatRelative(''), '');
      expect(PostTimestampFormatter.formatRelative('   '), '');
      expect(PostTimestampFormatter.formatFullLocal(null), '');
    });

    test(
      'parses Postgres UTC timestamp without Z suffix and converts to local',
      () {
        final parsed = PostTimestampFormatter.parseUtcTimestamp(
          '2026-12-21 08:30:00',
        );
        expect(parsed, isNotNull);
        expect(parsed!.isUtc, isTrue);
        expect(parsed.hour, 8);
        expect(
          PostTimestampFormatter.formatFullLocal('2026-12-21 08:30:00'),
          isNotEmpty,
        );
      },
    );
  });

  group('Text-only vs Image vs Video post rendering & media references', () {
    test('communityPostMediaReference treats empty/null as text-only', () {
      expect(communityPostMediaReference({'media_object_key': ''}), '');
      expect(communityPostMediaReference({'media_object_key': '   '}), '');
      expect(communityPostMediaReference({}), '');
      expect(
        communityPostMediaReference({'media_object_key': 'r2://u/m'}),
        'r2://u/m',
      );
    });

    testWidgets(
      'Text-only post in ProfileMediaDetailScreen renders no media AspectRatio or image box',
      (tester) async {
        const item = ProfileMediaItem(
          id: 'p1',
          ownerId: 'u1',
          ownerName: 'Aarav',
          caption: 'Text only post without any image or video.',
          createdAt: '2026-12-21T08:00:00Z',
        );
        expect(item.hasMedia, isFalse);
        expect(item.isVideo, isFalse);

        await tester.pumpWidget(
          const MaterialApp(home: ProfileMediaDetailScreen(item: item)),
        );
        expect(
          find.text('Text only post without any image or video.'),
          findsOneWidget,
        );
        expect(find.byType(AspectRatio), findsNothing);
        expect(find.byType(VyomNetworkImage), findsNothing);
        expect(find.textContaining('Published '), findsOneWidget);
      },
    );

    testWidgets(
      'Image post in ProfileMediaDetailScreen renders VyomNetworkImage and timestamp',
      (tester) async {
        const item = ProfileMediaItem(
          id: 'p2',
          ownerId: 'u1',
          ownerName: 'Aarav',
          caption: 'Sunset photo',
          imageUrl: 'assets/images/logo.png',
          createdAt: '2026-12-21T08:00:00Z',
        );
        expect(item.hasMedia, isTrue);

        await tester.pumpWidget(
          const MaterialApp(home: ProfileMediaDetailScreen(item: item)),
        );
        expect(find.byType(AspectRatio), findsOneWidget);
        expect(find.byType(VyomNetworkImage), findsOneWidget);
        expect(find.text('Sunset photo'), findsOneWidget);
        expect(find.textContaining('Published '), findsOneWidget);
      },
    );

    test('Video post item preserves videoUrl and thumbnailUrl', () {
      const item = ProfileMediaItem(
        id: 'p3',
        ownerId: 'u1',
        ownerName: 'Aarav',
        caption: 'Vibe video',
        videoUrl: 'r2://u1/vid1',
        thumbnailUrl: 'r2://u1/thumb1',
        createdAt: '2026-12-21T08:00:00Z',
      );
      expect(item.isVideo, isTrue);
      expect(item.hasMedia, isTrue);
    });
  });
}

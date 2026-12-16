import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/explore/utils/community_post_media_reference.dart';

void main() {
  group('communityPostMediaReference', () {
    test('prefers the current R2 media object reference', () {
      expect(
        communityPostMediaReference({
          'media_object_key': 'r2://owner/media-id',
          'media_url': 'https://legacy.example/post.jpg',
        }),
        'r2://owner/media-id',
      );
    });

    test('falls back to a legacy media_url', () {
      expect(
        communityPostMediaReference({
          'media_url': 'https://legacy.example/post.jpg',
        }),
        'https://legacy.example/post.jpg',
      );
    });

    test('treats missing and blank media references as text-only posts', () {
      expect(communityPostMediaReference({}), isEmpty);
      expect(
        communityPostMediaReference({'media_object_key': ' ', 'media_url': ''}),
        isEmpty,
      );
    });
  });
}

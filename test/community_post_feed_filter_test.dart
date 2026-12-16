import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/community/services/community_post_feed_filter.dart';

void main() {
  group('Explore public feed isolation', () {
    final publicPost = <String, dynamic>{
      'id': 'public-1',
      'community_id': null,
      'visibility': 'public',
      'is_private': false,
      'user_id': 'author-a',
    };
    final circlePost = <String, dynamic>{
      'id': 'circle-1',
      'community_id': 'circle-a',
      'visibility': 'circle',
      'is_private': false,
      'user_id': 'author-b',
    };
    final privatePost = <String, dynamic>{
      'id': 'private-1',
      'community_id': null,
      'visibility': 'public',
      'is_private': true,
      'user_id': 'author-c',
    };

    test('public post appears in Explore', () {
      expect(CommunityPostFeedFilter.publicExplorePage([publicPost]), [
        publicPost,
      ]);
    });

    test('Circle-only post does not appear in Explore', () {
      expect(CommunityPostFeedFilter.publicExplorePage([circlePost]), isEmpty);
    });

    test('private post does not appear in Explore', () {
      expect(CommunityPostFeedFilter.publicExplorePage([privatePost]), isEmpty);
    });

    test('Circle member can access permitted Circle content', () {
      expect(
        CommunityPostFeedFilter.isAuthorizedCirclePost(
          circlePost,
          communityId: 'circle-a',
          isMember: true,
          currentUserId: 'member-a',
        ),
        isTrue,
      );
    });

    test('non-member cannot access Circle content', () {
      expect(
        CommunityPostFeedFilter.isAuthorizedCirclePost(
          circlePost,
          communityId: 'circle-a',
          isMember: false,
          currentUserId: 'outsider',
        ),
        isFalse,
      );
    });

    test('geo discovery metadata does not change Circle member access', () {
      final countryCirclePost = <String, dynamic>{
        ...circlePost,
        'geo_scope': 'country',
        'country': 'Canada',
      };

      expect(
        CommunityPostFeedFilter.isAuthorizedCirclePost(
          countryCirclePost,
          communityId: 'circle-a',
          isMember: true,
          currentUserId: 'member-a',
        ),
        isTrue,
      );
    });

    test('pagination is applied after public eligibility filtering', () {
      final rows = [
        circlePost,
        privatePost,
        publicPost,
        {...publicPost, 'id': 'public-2'},
      ];

      expect(
        CommunityPostFeedFilter.publicExplorePage(
          rows,
          offset: 1,
          limit: 1,
        ).map((row) => row['id']),
        ['public-2'],
      );
    });
  });
}

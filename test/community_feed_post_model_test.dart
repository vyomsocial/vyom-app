import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/community/models/community_feed_post_model.dart';

void main() {
  test('maps persisted community poll data into an interactive feed post', () {
    final post = CommunityFeedPostModel.fromDatabaseRow({
      'id': '9c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'author_name': 'A VYOM Member',
      'circle_name': 'Architecture Circle',
      'title': 'Which space feels more welcoming?',
      'content': 'Cast your vote and let the circle know your perspective.',
      'post_type': 'question',
      'media_object_key': 'https://storage.example/poll-cover.png',
      'media_type': 'image',
      'likes_count': 4,
      'comments_count': 2,
      'is_liked': true,
      'is_bookmarked': true,
      'poll_id': '8c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'poll_options': [
        {'text': 'A warm reading room', 'votes': 3},
        {'text': 'A garden terrace', 'votes': 5},
      ],
      'user_voted_index': 1,
      'can_vote': true,
      'show_poll_results': true,
      'tags': ['Poll'],
    });

    expect(post.id, '9c733e3d-c211-4b9d-9f71-8aaf5b131607');
    expect(post.postType, PostType.poll);
    expect(post.pollId, '8c733e3d-c211-4b9d-9f71-8aaf5b131607');
    expect(post.pollOptions?.map((option) => option.votes), [3, 5]);
    expect(post.userVotedIndex, 1);
    expect(post.canVote, isTrue);
    expect(post.showPollResults, isTrue);
    expect(post.mediaUrl, 'https://storage.example/poll-cover.png');
    expect(post.likesCount, 4);
    expect(post.commentsCount, 2);
    expect(post.isLiked, isTrue);
    expect(post.isBookmarked, isTrue);
  });

  test('does not classify a regular question post as a poll', () {
    final post = CommunityFeedPostModel.fromDatabaseRow({
      'id': '9c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'post_type': 'question',
      'title': 'A question for the circle',
      'content': 'What do you think?',
    });

    expect(post.postType, PostType.question);
    expect(post.pollId, isNull);
    expect(post.pollOptions, isNull);
  });

  test('preserves poll-results failure state for the feed UI', () {
    final post = CommunityFeedPostModel.fromDatabaseRow({
      'id': '9c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'poll_id': '8c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'poll_options': [
        {'text': 'Option A', 'votes': 0},
      ],
      'show_poll_results': false,
      'poll_results_error':
          'Poll results are unavailable. Please try again later.',
    });

    expect(post.showPollResults, isFalse);
    expect(
      post.pollResultsError,
      'Poll results are unavailable. Please try again later.',
    );
    expect(
      post.copyWith(content: 'Updated').pollResultsError,
      post.pollResultsError,
    );
  });

  test('preserves video media type for community feed rendering', () {
    final post = CommunityFeedPostModel.fromDatabaseRow({
      'id': '9c733e3d-c211-4b9d-9f71-8aaf5b131607',
      'title': 'A video post',
      'content': 'Shared from Explore',
      'media_url': 'r2://owner/media',
      'media_type': 'video',
    });

    expect(post.mediaType, 'video');
    expect(post.postType, PostType.video);
    expect(post.mediaUrl, 'r2://owner/media');
  });
}

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/explore/services/explore_feed_ranker.dart';

void main() {
  test('ranks posts matching viewer interests ahead of unrelated posts', () {
    final ranked = ExploreFeedRanker.rank(
      items: const [
        _Post('unrelated', 'creator-one', 'Weekend update', ['family']),
        _Post('travel', 'creator-two', 'A trip to the mountains', ['travel']),
      ],
      describe: (post) => post.toRankingItem(),
      interests: {'travel'},
      random: Random(4),
    );

    expect(ranked.first.id, 'travel');
  });

  test('refresh rotates the previous first post and removes duplicate ids', () {
    const posts = [
      _Post('one', 'creator-one', 'Art', [
        'art',
      ], 'https://cdn.example.com/art.jpg?token=one'),
      _Post('two', 'creator-two', 'Music', ['music']),
      _Post('two', 'creator-two', 'Duplicate', ['music']),
      _Post('three', 'creator-three', 'Duplicate image', [
        'art',
      ], 'https://cdn.example.com/art.jpg?token=two'),
    ];

    final firstLoad = ExploreFeedRanker.rank(
      items: posts,
      describe: (post) => post.toRankingItem(),
      interests: const {},
      random: Random(3),
    );
    final refreshed = ExploreFeedRanker.rank(
      items: posts,
      describe: (post) => post.toRankingItem(),
      interests: const {},
      previousFirstId: firstLoad.first.id,
      random: Random(3),
    );

    expect(refreshed, hasLength(2));
    expect(refreshed.first.id, isNot(firstLoad.first.id));
    expect(refreshed.map((post) => post.id).toSet(), {'one', 'two'});
  });
}

class _Post {
  const _Post(
    this.id,
    this.creatorId,
    this.text,
    this.tags, [
    this.mediaUrl = '',
  ]);

  final String id;
  final String creatorId;
  final String text;
  final List<String> tags;
  final String mediaUrl;

  ExploreRankingItem toRankingItem() => ExploreRankingItem(
    id: id,
    creatorId: creatorId,
    text: text,
    tags: tags,
    mediaUrl: mediaUrl,
  );
}

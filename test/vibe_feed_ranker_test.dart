import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/vibe/services/vibe_feed_ranker.dart';

void main() {
  test('ranks videos matching the viewer interests first', () {
    final ranked = VibeFeedRanker.rank(
      items: const [
        _Item('cooking', 'chef', {'cooking'}),
        _Item('hiking', 'guide', {'hiking'}),
      ],
      describe: (item) => item.toRankingItem(),
      interests: {'hiking'},
      tagAffinity: const {},
      seenIds: const {},
      userCity: '',
      category: 'For You',
      random: Random(4),
    );

    expect(ranked.first.id, 'hiking');
  });

  test('refresh rotates the previous first video when alternatives exist', () {
    const items = [
      _Item('one', 'creator-one', {'art'}),
      _Item('two', 'creator-two', {'music'}),
      _Item('three', 'creator-three', {'travel'}),
    ];

    final firstLoad = VibeFeedRanker.rank(
      items: items,
      describe: (item) => item.toRankingItem(),
      interests: const {},
      tagAffinity: const {},
      seenIds: const {},
      userCity: '',
      category: 'For You',
      random: Random(3),
    );
    final refreshed = VibeFeedRanker.rank(
      items: items,
      describe: (item) => item.toRankingItem(),
      interests: const {},
      tagAffinity: const {},
      seenIds: const {},
      userCity: '',
      category: 'For You',
      previousFirstId: firstLoad.first.id,
      random: Random(3),
    );

    expect(refreshed.first.id, isNot(firstLoad.first.id));
    expect(refreshed.map((item) => item.id).toSet(), {'one', 'two', 'three'});
  });

  test('removes duplicate media records by id', () {
    final ranked = VibeFeedRanker.rank(
      items: const [
        _Item('same', 'creator', {'music'}),
        _Item('same', 'creator', {'travel'}),
        _Item('unique', 'other', {'art'}),
      ],
      describe: (item) => item.toRankingItem(),
      interests: const {},
      tagAffinity: const {},
      seenIds: const {},
      userCity: '',
      category: 'For You',
      random: Random(1),
    );

    expect(ranked.map((item) => item.id).toSet(), {'same', 'unique'});
    expect(ranked, hasLength(2));
  });
}

class _Item {
  const _Item(this.id, this.creatorId, this.keywords);

  final String id;
  final String creatorId;
  final Set<String> keywords;

  VibeRankingItem toRankingItem() => VibeRankingItem(
    id: id,
    creatorId: creatorId,
    keywords: keywords,
    searchableText: '',
    location: '',
    likes: 0,
    comments: 0,
    compatibility: 0,
  );
}

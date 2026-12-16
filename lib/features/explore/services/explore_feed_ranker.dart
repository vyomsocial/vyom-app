import 'dart:math';

class ExploreRankingItem {
  const ExploreRankingItem({
    required this.id,
    required this.creatorId,
    required this.text,
    required this.tags,
    this.mediaUrl = '',
  });

  final String id;
  final String creatorId;
  final String text;
  final List<String> tags;
  final String mediaUrl;
}

class ExploreFeedRanker {
  const ExploreFeedRanker._();

  static List<T> rank<T>({
    required Iterable<T> items,
    required ExploreRankingItem Function(T item) describe,
    required Set<String> interests,
    String? previousFirstId,
    Random? random,
  }) {
    final rng = random ?? Random();
    final uniqueItems = <T>[];
    final seenIds = <String>{};
    final seenMedia = <String>{};

    for (final item in items) {
      final details = describe(item);
      final id = details.id.trim();
      if (id.isEmpty || seenIds.contains(id)) continue;
      final mediaUrl = details.mediaUrl.trim();
      final mediaIdentity = mediaUrl.isEmpty
          ? ''
          : (Uri.tryParse(mediaUrl)
                    ?.replace(query: '', fragment: '')
                    .toString() ??
                mediaUrl);
      if (mediaIdentity.isNotEmpty && !seenMedia.add(mediaIdentity)) continue;
      seenIds.add(id);
      uniqueItems.add(item);
    }

    final normalizedInterests = interests
        .map((interest) => interest.trim().toLowerCase())
        .where((interest) => interest.isNotEmpty)
        .toList();
    final scoredItems = uniqueItems.map((item) {
      final details = describe(item);
      final searchableText = '${details.text} ${details.tags.join(' ')}'
          .toLowerCase();
      var relevanceScore = 0;
      for (final interest in normalizedInterests) {
        if (searchableText.contains(interest)) relevanceScore++;
      }

      return (
        item: item,
        details: details,
        score: relevanceScore * 8 + rng.nextDouble() * 2,
      );
    }).toList()..sort((first, second) => second.score.compareTo(first.score));

    final creatorQueues = <String, List<(T, ExploreRankingItem)>>{};
    for (final entry in scoredItems) {
      final creatorId = entry.details.creatorId.trim().toLowerCase();
      final key = creatorId.isEmpty ? entry.details.id : creatorId;
      creatorQueues.putIfAbsent(key, () => []).add((entry.item, entry.details));
    }

    final interleaved = <(T, ExploreRankingItem)>[];
    final queues = creatorQueues.values.toList();
    for (var index = 0; interleaved.length < scoredItems.length; index++) {
      var added = false;
      for (final queue in queues) {
        if (index < queue.length) {
          interleaved.add(queue[index]);
          added = true;
        }
      }
      if (!added) break;
    }

    if (interleaved.length > 1 && interleaved.first.$2.id == previousFirstId) {
      final nextDifferent = interleaved.indexWhere(
        (entry) => entry.$2.id != previousFirstId,
        1,
      );
      if (nextDifferent > 0) {
        final firstBatch = interleaved.sublist(0, nextDifferent);
        interleaved
          ..removeRange(0, nextDifferent)
          ..addAll(firstBatch);
      }
    }

    return interleaved.map((entry) => entry.$1).toList();
  }
}

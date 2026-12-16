import 'dart:math';

class VibeRankingItem {
  const VibeRankingItem({
    required this.id,
    required this.creatorId,
    required this.keywords,
    required this.searchableText,
    required this.location,
    required this.likes,
    required this.comments,
    required this.compatibility,
  });

  final String id;
  final String creatorId;
  final Set<String> keywords;
  final String searchableText;
  final String location;
  final int likes;
  final int comments;
  final int compatibility;
}

class VibeFeedRanker {
  const VibeFeedRanker._();

  static List<T> rank<T>({
    required Iterable<T> items,
    required VibeRankingItem Function(T item) describe,
    required Set<String> interests,
    required Map<String, double> tagAffinity,
    required Set<String> seenIds,
    required String userCity,
    required String category,
    String? previousFirstId,
    Random? random,
  }) {
    final rng = random ?? Random();
    final unique = <T>[];
    final seenContent = <String>{};

    for (final item in items) {
      final details = describe(item);
      final id = details.id.trim();
      if (id.isEmpty || !seenContent.add(id)) continue;
      unique.add(item);
    }

    final scored = unique.map((item) {
      final details = describe(item);
      final text = details.searchableText.toLowerCase();
      var score = 0.0;

      for (final interest in interests) {
        final normalized = interest.trim().toLowerCase();
        if (normalized.isEmpty) continue;
        if (details.keywords.contains(normalized) ||
            text.contains(normalized) ||
            details.keywords.any((keyword) => keyword.contains(normalized))) {
          score += 4.5;
        }
      }

      for (final keyword in details.keywords) {
        score += (tagAffinity[keyword] ?? 0) * 0.6;
      }

      if (category == 'Trending') {
        score += (details.likes + details.comments * 2).clamp(0, 50) * 0.25;
      } else if (category == 'SoulMatch') {
        score += (details.compatibility - 85) * 0.6;
      } else if (category == 'Nearby' && userCity.isNotEmpty) {
        if (details.location.toLowerCase().contains(userCity)) score += 8;
      }

      score += seenIds.contains(details.id) ? -4 : 2.5;
      score += rng.nextDouble() * 4;
      return (item: item, details: details, score: score);
    }).toList()..sort((first, second) => second.score.compareTo(first.score));

    final creators = <String, List<(T, VibeRankingItem)>>{};
    for (final entry in scored) {
      creators.putIfAbsent(entry.details.creatorId.toLowerCase(), () => []).add(
        (entry.item, entry.details),
      );
    }

    final interleaved = <(T, VibeRankingItem)>[];
    final queues = creators.values.toList();
    for (var index = 0; interleaved.length < scored.length; index++) {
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

  static Set<String> extractKeywords(Iterable<String> values) {
    return values
        .join(' ')
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.length >= 3)
        .toSet();
  }
}

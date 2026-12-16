/// Client-side defense in depth for Explore and Circle post collections.
/// Database RLS and feed predicates remain the authorization boundary.
class CommunityPostFeedFilter {
  const CommunityPostFeedFilter._();

  static bool isPublicExplorePost(Map<String, dynamic> row) =>
      row['community_id'] == null &&
      row['visibility'] == 'public' &&
      row['is_private'] != true;

  static bool isAuthorizedCirclePost(
    Map<String, dynamic> row, {
    required String communityId,
    required bool isMember,
    required String? currentUserId,
  }) =>
      isMember &&
      row['community_id']?.toString() == communityId &&
      row['visibility'] == 'circle' &&
      (row['is_private'] != true ||
          row['user_id']?.toString() == currentUserId);

  /// Filters before applying the requested page so hidden rows cannot consume
  /// page slots or reappear when callers advance the offset.
  static List<Map<String, dynamic>> publicExplorePage(
    Iterable<Map<String, dynamic>> rows, {
    int offset = 0,
    int? limit,
  }) {
    final eligible = rows
        .where(isPublicExplorePost)
        .skip(offset < 0 ? 0 : offset);
    return (limit == null ? eligible : eligible.take(limit < 0 ? 0 : limit))
        .toList(growable: false);
  }
}

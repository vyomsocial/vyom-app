import '../../../core/routes/route_names.dart';

enum NotificationDestination {
  chat,
  post,
  profile,
  community,
  communityInvite,
  supportTicket,
  virtualDate,
  trustCenter,
  discover,
}

class NotificationCommunityDetails {
  const NotificationCommunityDetails({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
  });

  final String id;
  final String name;
  final String category;
  final String description;

  static NotificationCommunityDetails? fromRow({
    required String requestedId,
    required Map<String, dynamic>? row,
  }) {
    final expectedId = requestedId.trim();
    final actualId = NotificationPayload._nonEmpty(row?['id']);
    if (row == null ||
        expectedId.isEmpty ||
        actualId == null ||
        actualId.toLowerCase() != expectedId.toLowerCase()) {
      return null;
    }

    return NotificationCommunityDetails(
      id: actualId,
      name: NotificationPayload._nonEmpty(row['name']) ?? 'Community',
      category: NotificationPayload._nonEmpty(row['category']) ?? 'General',
      description: NotificationPayload._nonEmpty(row['description']) ?? '',
    );
  }
}

/// Resolves current structured notification columns and older encoded rows.
class NotificationPayload {
  static const _followEventTypes = {
    'follow',
    'user_follow',
    'user_follows',
    'new_follower',
  };

  const NotificationPayload({
    required this.eventType,
    required this.entityId,
    required this.actorId,
    required this.userId,
  });

  final String eventType;
  final String? entityId;
  final String? actorId;
  final String? userId;

  static bool isValidUuid(String value) {
    if (value.trim().isEmpty) return false;
    return RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(value.trim());
  }

  factory NotificationPayload.fromRow(Map<String, dynamic> row) {
    final legacyParts = _nonEmpty(row['type'])?.split('|') ?? const <String>[];
    final eventType = _firstNonEmpty([
      row['event_type'],
      row['base_type'],
      if (legacyParts.isNotEmpty) legacyParts.first,
    ]);

    return NotificationPayload(
      eventType: (eventType ?? 'general').toLowerCase(),
      entityId: _firstNonEmpty([
        row['entity_id'],
        row['target_id'],
        if (legacyParts.length > 1) legacyParts[1],
      ]),
      actorId: _firstNonEmpty([
        row['actor_id'],
        if (legacyParts.length > 2) legacyParts[2],
      ]),
      userId: _nonEmpty(row['user_id']),
    );
  }

  /// Includes explicit compatibility aliases without asserting that each is
  /// emitted by a production writer.
  NotificationDestination get destination {
    switch (eventType) {
      case 'message':
      case 'chat':
      case 'direct_message':
        return NotificationDestination.chat;
      case 'post_like':
      case 'post_comment':
      case 'comment':
      case 'community_comment':
        return NotificationDestination.post;
      // Accepted compatibility aliases; local writers use post_like and
      // post_comment and store the post ID as entity_id.
      case 'community_like':
      case 'community_post_likes':
      case 'community_post_comments':
        return NotificationDestination.post;
      case 'community_invite':
        return NotificationDestination.communityInvite;
      case 'community':
        return NotificationDestination.community;
      case 'support_reply':
      case 'support_ticket_reply':
        return NotificationDestination.supportTicket;
      case 'profile_like':
      case 'like':
      case 'friend_request':
      case 'friend_accepted':
      case 'follow':
      case 'user_follow':
      case 'user_follows':
      case 'new_follower':
      case 'connect':
      case 'connect_request':
        return NotificationDestination.profile;
      case 'match':
      case 'match_created':
        return NotificationDestination.chat;
      case 'date':
      case 'date_invite':
      case 'virtual_date':
      case 'virtual_date_invite':
        return NotificationDestination.virtualDate;
      case 'safety':
      case 'verify':
      case 'verification':
      case 'safety_alert':
        return NotificationDestination.trustCenter;
      default:
        return NotificationDestination.discover;
    }
  }

  String get fallbackRoute => switch (destination) {
    NotificationDestination.chat => RouteNames.chats,
    NotificationDestination.post ||
    NotificationDestination.community ||
    NotificationDestination.communityInvite => RouteNames.community,
    NotificationDestination.profile =>
      _followEventTypes.contains(eventType)
          ? RouteNames.explore
          : RouteNames.aiRecommended,
    NotificationDestination.supportTicket => RouteNames.helpCenter,
    NotificationDestination.virtualDate => RouteNames.virtualDateHome,
    NotificationDestination.trustCenter => RouteNames.trustCenter,
    NotificationDestination.discover => RouteNames.discover,
  };

  static String? _nonEmpty(Object? value) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? null : text;
  }

  static String? _firstNonEmpty(Iterable<Object?> values) {
    for (final value in values) {
      final text = _nonEmpty(value);
      if (text != null) return text;
    }
    return null;
  }
}

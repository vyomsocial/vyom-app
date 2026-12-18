import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/features/notifications/models/notification_payload.dart';

void main() {
  group('NotificationPayload', () {
    test('reads structured fields and maps follow navigation', () {
      final notification = NotificationPayload.fromRow({
        'event_type': 'follow',
        'entity_id': 'follow-entity',
        'actor_id': 'follower-id',
        'user_id': 'recipient-id',
      });

      expect(notification.eventType, 'follow');
      expect(notification.entityId, 'follow-entity');
      expect(notification.actorId, 'follower-id');
      expect(notification.userId, 'recipient-id');
      expect(notification.destination, NotificationDestination.profile);
      expect(notification.fallbackRoute, RouteNames.explore);
    });

    test('supports legacy encoded rows and explicit legacy target_id', () {
      final encoded = NotificationPayload.fromRow({
        'type': 'post_comment|post-from-type|actor-from-type',
        'user_id': 'recipient-id',
      });
      final targetColumn = NotificationPayload.fromRow({
        'type': 'post_like|post-from-type|actor-from-type',
        'target_id': 'post-from-column',
        'actor_id': 'actor-from-column',
      });

      expect(encoded.eventType, 'post_comment');
      expect(encoded.entityId, 'post-from-type');
      expect(encoded.actorId, 'actor-from-type');
      expect(encoded.destination, NotificationDestination.post);
      expect(encoded.fallbackRoute, RouteNames.community);
      expect(targetColumn.entityId, 'post-from-column');
      expect(targetColumn.actorId, 'actor-from-column');
    });

    test('structured fields take priority over conflicting legacy values', () {
      final notification = NotificationPayload.fromRow({
        'event_type': 'community_invite',
        'entity_id': 'structured-circle',
        'actor_id': 'structured-actor',
        'user_id': 'recipient-id',
        'type': 'post_comment|legacy-post|legacy-actor',
        'target_id': 'legacy-target-column',
      });

      expect(notification.eventType, 'community_invite');
      expect(notification.entityId, 'structured-circle');
      expect(notification.actorId, 'structured-actor');
      expect(notification.userId, 'recipient-id');
      expect(notification.destination, NotificationDestination.communityInvite);
      expect(notification.fallbackRoute, RouteNames.community);
    });

    test('maps event names and compatibility aliases to destinations', () {
      final destinations = <String, NotificationDestination>{
        'profile_like': NotificationDestination.profile,
        'post_like': NotificationDestination.post,
        'post_comment': NotificationDestination.post,
        'community_like': NotificationDestination.post,
        'community_post_likes': NotificationDestination.post,
        'community_post_comments': NotificationDestination.post,
        'community_invite': NotificationDestination.communityInvite,
        'message': NotificationDestination.chat,
        'direct_message': NotificationDestination.chat,
        'support_reply': NotificationDestination.supportTicket,
      };

      for (final entry in destinations.entries) {
        final notification = NotificationPayload.fromRow({
          'event_type': entry.key,
        });
        expect(notification.destination, entry.value, reason: entry.key);
      }

      final fallbackRoutes = <String, String>{
        'follow': RouteNames.explore,
        'profile_like': RouteNames.aiRecommended,
        'post_like': RouteNames.community,
        'community_like': RouteNames.community,
        'community_post_likes': RouteNames.community,
        'community_post_comments': RouteNames.community,
        'community_invite': RouteNames.community,
        'message': RouteNames.chats,
        'direct_message': RouteNames.chats,
        'support_reply': RouteNames.helpCenter,
      };
      for (final entry in fallbackRoutes.entries) {
        expect(
          NotificationPayload.fromRow({'event_type': entry.key}).fallbackRoute,
          entry.value,
          reason: entry.key,
        );
      }

      final postLike = NotificationPayload.fromRow({
        'event_type': 'community_like',
        'entity_id': 'community-like-post-id',
      });
      final pluralPostLike = NotificationPayload.fromRow({
        'event_type': 'community_post_likes',
        'entity_id': 'post-id',
      });
      final postComment = NotificationPayload.fromRow({
        'event_type': 'community_post_comments',
        'entity_id': 'commented-post-id',
      });
      final invite = NotificationPayload.fromRow({
        'event_type': 'community_invite',
        'entity_id': 'community-id',
      });
      final directMessage = NotificationPayload.fromRow({
        'event_type': 'direct_message',
        'entity_id': 'conversation-id',
      });
      final supportReply = NotificationPayload.fromRow({
        'event_type': 'support_reply',
        'entity_id': 'ticket-id',
      });

      expect(postLike.entityId, 'community-like-post-id');
      expect(pluralPostLike.entityId, 'post-id');
      expect(postComment.entityId, 'commented-post-id');
      expect(invite.entityId, 'community-id');
      expect(directMessage.entityId, 'conversation-id');
      expect(supportReply.entityId, 'ticket-id');
    });

    test('maps the confirmed Supabase event types and their target IDs', () {
      final friendRequest = NotificationPayload.fromRow({
        'event_type': 'friend_request',
        'actor_id': '11111111-1111-4111-8111-111111111111',
        'entity_id': 'request-id',
      });
      final friendAccepted = NotificationPayload.fromRow({
        'event_type': 'friend_accepted',
        'actor_id': '33333333-3333-4333-8333-333333333333',
        'entity_id': 'request-id',
      });
      final communityComment = NotificationPayload.fromRow({
        'event_type': 'community_comment',
        'actor_id': '44444444-4444-4444-8444-444444444444',
        'entity_id': '22222222-2222-4222-8222-222222222222',
      });

      expect(friendRequest.destination, NotificationDestination.profile);
      expect(friendRequest.actorId, '11111111-1111-4111-8111-111111111111');
      expect(friendAccepted.destination, NotificationDestination.profile);
      expect(friendAccepted.actorId, '33333333-3333-4333-8333-333333333333');
      expect(communityComment.destination, NotificationDestination.post);
      expect(communityComment.entityId, '22222222-2222-4222-8222-222222222222');
      expect(communityComment.actorId, '44444444-4444-4444-8444-444444444444');
    });

    test('handles missing or malformed target IDs safely', () {
      final missingActor = NotificationPayload.fromRow({
        'event_type': 'friend_request',
      });
      final invalidActor = NotificationPayload.fromRow({
        'event_type': 'friend_accepted',
        'actor_id': 'not-a-user-id',
      });
      final missingEntity = NotificationPayload.fromRow({
        'event_type': 'community_comment',
      });
      final invalidEntity = NotificationPayload.fromRow({
        'event_type': 'community_comment',
        'entity_id': 'not-a-post-id',
      });

      expect(missingActor.actorId, isNull);
      expect(missingActor.destination, NotificationDestination.profile);
      expect(missingActor.fallbackRoute, RouteNames.aiRecommended);
      expect(invalidActor.actorId, 'not-a-user-id');
      expect(invalidActor.destination, NotificationDestination.profile);
      expect(invalidActor.fallbackRoute, RouteNames.aiRecommended);
      expect(missingEntity.entityId, isNull);
      expect(missingEntity.destination, NotificationDestination.post);
      expect(missingEntity.fallbackRoute, RouteNames.community);
      expect(invalidEntity.entityId, 'not-a-post-id');
      expect(invalidEntity.destination, NotificationDestination.post);
      expect(
        NotificationPayload.isValidUuid('22222222-2222-4222-8222-222222222222'),
        isTrue,
      );
      expect(NotificationPayload.isValidUuid('not-a-post-id'), isFalse);
    });

    test('uses generic community text when details are missing', () {
      final details = NotificationCommunityDetails.fromRow(
        requestedId: 'community-id',
        row: {
          'id': 'community-id',
          'name': '  ',
          'category': null,
          'description': null,
        },
      );

      expect(details, isNotNull);
      expect(details!.id, 'community-id');
      expect(details.name, 'Community');
      expect(details.category, 'General');
      expect(details.description, '');
    });

    test('uses community details only for the requested community ID', () {
      final details = NotificationCommunityDetails.fromRow(
        requestedId: 'community-id',
        row: {
          'id': 'community-id',
          'name': 'Quiet Readers',
          'category': 'Books',
          'description': 'A local reading circle.',
        },
      );

      expect(details, isNotNull);
      expect(details!.name, 'Quiet Readers');
      expect(details.category, 'Books');
      expect(details.description, 'A local reading circle.');
    });

    test('rejects details returned for a different community ID', () {
      expect(
        NotificationCommunityDetails.fromRow(
          requestedId: 'requested-community',
          row: {
            'id': 'different-community',
            'name': 'Another circle',
            'category': 'Private',
          },
        ),
        isNull,
      );
    });

    test('handles missing, null, blank, and unknown event types safely', () {
      for (final row in <Map<String, dynamic>>[
        const {},
        {'event_type': null, 'type': null},
        {'event_type': '  ', 'type': ' '},
        {'event_type': 'future_event'},
        {'event_type': 'unknown_community_invite'},
      ]) {
        final notification = NotificationPayload.fromRow(row);
        expect(notification.destination, NotificationDestination.discover);
        expect(notification.fallbackRoute, RouteNames.discover);
      }
      expect(NotificationPayload.fromRow(const {}).eventType, 'general');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vyom/features/chat/services/unread_message_subscription_policy.dart';

void main() {
  group('UnreadMessageSubscriptionPolicy', () {
    test('filters inserts to messages from another sender', () {
      final filter = UnreadMessageSubscriptionPolicy.incomingFilter(
        'recipient-id',
      );

      expect(filter.type, PostgresChangeFilterType.neq);
      expect(filter.column, 'sender_id');
      expect(filter.value, 'recipient-id');
    });

    test('refreshes unread count only for incoming messages', () {
      expect(
        UnreadMessageSubscriptionPolicy.isIncomingSender(
          senderId: 'sender-id',
          userId: 'recipient-id',
        ),
        isTrue,
      );
      expect(
        UnreadMessageSubscriptionPolicy.isIncomingSender(
          senderId: 'recipient-id',
          userId: 'recipient-id',
        ),
        isFalse,
      );
      expect(
        UnreadMessageSubscriptionPolicy.isIncomingSender(
          senderId: null,
          userId: 'recipient-id',
        ),
        isFalse,
      );
    });
  });
}

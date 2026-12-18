import 'package:supabase_flutter/supabase_flutter.dart';

/// Limits unread refreshes to messages sent by someone other than the user.
/// Message visibility is additionally restricted by the messages RLS policy
/// to conversations the signed-in user participates in.
class UnreadMessageSubscriptionPolicy {
  const UnreadMessageSubscriptionPolicy._();

  static PostgresChangeFilter incomingFilter(String userId) {
    return PostgresChangeFilter(
      type: PostgresChangeFilterType.neq,
      column: 'sender_id',
      value: userId,
    );
  }

  static bool isIncomingSender({
    required String? senderId,
    required String userId,
  }) {
    return senderId != null && senderId.isNotEmpty && senderId != userId;
  }
}

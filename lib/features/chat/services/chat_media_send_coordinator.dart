typedef ChatMessageLookup = Future<Map<String, dynamic>?> Function();
typedef ChatMediaUpload = Future<void> Function();
typedef ChatMessageInsert = Future<Map<String, dynamic>?> Function();

enum ChatMediaSendState { sent, failed, uncertain }

class ChatMediaSendResult {
  const ChatMediaSendResult({
    required this.state,
    this.message,
    this.row,
    this.retryable = false,
  });

  final ChatMediaSendState state;
  final String? message;
  final Map<String, dynamic>? row;
  final bool retryable;
}

/// Coordinates one media-send operation. A client UUID is reused for the
/// storage path and database idempotency key; the database unique index is the
/// cross-process duplicate guard, while this map collapses simultaneous taps
/// inside one screen instance.
class ChatMediaSendCoordinator {
  final Map<String, Future<ChatMediaSendResult>> _inFlight = {};

  Future<ChatMediaSendResult> send({
    required String clientMessageId,
    required ChatMessageLookup findExisting,
    required ChatMediaUpload uploadIfMissing,
    required ChatMessageInsert insertMessage,
  }) {
    final current = _inFlight[clientMessageId];
    if (current != null) return current;

    final operation = _send(
      findExisting: findExisting,
      uploadIfMissing: uploadIfMissing,
      insertMessage: insertMessage,
    );
    _inFlight[clientMessageId] = operation;
    return operation.whenComplete(() {
      if (identical(_inFlight[clientMessageId], operation)) {
        _inFlight.remove(clientMessageId);
      }
    });
  }

  Future<ChatMediaSendResult> _send({
    required ChatMessageLookup findExisting,
    required ChatMediaUpload uploadIfMissing,
    required ChatMessageInsert insertMessage,
  }) async {
    try {
      final existing = await findExisting();
      if (existing != null) {
        return ChatMediaSendResult(
          state: ChatMediaSendState.sent,
          row: existing,
        );
      }
    } catch (_) {
      return const ChatMediaSendResult(
        state: ChatMediaSendState.uncertain,
        message: 'Could not check whether this attachment was already sent.',
        retryable: true,
      );
    }

    try {
      await uploadIfMissing();
    } catch (error) {
      final detail = error.toString().trim();
      return ChatMediaSendResult(
        state: ChatMediaSendState.uncertain,
        message: detail.isNotEmpty
            ? detail
            : 'Upload status is unclear. Retry safely checks the same file.',
        retryable: true,
      );
    }

    try {
      final inserted = await insertMessage();
      if (inserted != null) {
        return ChatMediaSendResult(
          state: ChatMediaSendState.sent,
          row: inserted,
        );
      }
      return const ChatMediaSendResult(
        state: ChatMediaSendState.failed,
        message: 'The attachment could not be saved to this chat.',
        retryable: true,
      );
    } catch (_) {
      return const ChatMediaSendResult(
        state: ChatMediaSendState.uncertain,
        message:
            'Message status is unclear. Retry will check before resending.',
        retryable: true,
      );
    }
  }
}

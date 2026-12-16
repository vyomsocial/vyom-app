import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/chat/services/chat_media_send_coordinator.dart';

void main() {
  group('Chat media idempotent send lifecycle', () {
    const key = 'c22e84b5-469f-4fcb-a31d-94d91c920bd3';
    const path = 'chat/conversation/sender/$key.pdf';

    test(
      'successful insert creates one message and one stable attachment',
      () async {
        final coordinator = ChatMediaSendCoordinator();
        final objects = <String>{};
        final messages = <String, Map<String, dynamic>>{};
        var insertCount = 0;

        final result = await coordinator.send(
          clientMessageId: key,
          findExisting: () async => messages[key],
          uploadIfMissing: () async {
            objects.add(path);
          },
          insertMessage: () async {
            insertCount++;
            return messages[key] = {'id': 'message-1', 'content': path};
          },
        );

        expect(result.state, ChatMediaSendState.sent);
        expect(insertCount, 1);
        expect(objects, {path});
        expect(messages, hasLength(1));
      },
    );

    test(
      'definite insert failure is retryable and does not delete the object',
      () async {
        final coordinator = ChatMediaSendCoordinator();
        final objects = <String>{};

        final result = await coordinator.send(
          clientMessageId: key,
          findExisting: () async => null,
          uploadIfMissing: () async => objects.add(path),
          insertMessage: () async => null,
        );

        expect(result.state, ChatMediaSendState.failed);
        expect(result.retryable, isTrue);
        expect(objects, {path});
      },
    );

    test(
      'commit with lost response reconciles on retry without duplicates',
      () async {
        final coordinator = ChatMediaSendCoordinator();
        final objects = <String>{};
        final messages = <String, Map<String, dynamic>>{};
        var uploads = 0;
        var inserts = 0;

        Future<Map<String, dynamic>?> insertWithLostResponse() async {
          inserts++;
          messages.putIfAbsent(key, () => {'id': 'message-1', 'content': path});
          throw StateError('response lost after commit');
        }

        Future<ChatMediaSendResult> send() => coordinator.send(
          clientMessageId: key,
          findExisting: () async => messages[key],
          uploadIfMissing: () async {
            uploads++;
            objects.add(path);
          },
          insertMessage: insertWithLostResponse,
        );

        final first = await send();
        expect(first.state, ChatMediaSendState.uncertain);
        final retry = await send();

        expect(retry.state, ChatMediaSendState.sent);
        expect(uploads, 1);
        expect(inserts, 1);
        expect(objects, {path});
        expect(messages, hasLength(1));
      },
    );

    test('two concurrent retries share one operation', () async {
      final coordinator = ChatMediaSendCoordinator();
      final uploadStarted = Completer<void>();
      final allowUpload = Completer<void>();
      var uploadCount = 0;
      var insertCount = 0;

      Future<ChatMediaSendResult> send() => coordinator.send(
        clientMessageId: key,
        findExisting: () async => null,
        uploadIfMissing: () async {
          uploadCount++;
          uploadStarted.complete();
          await allowUpload.future;
        },
        insertMessage: () async {
          insertCount++;
          return {'id': 'message-1'};
        },
      );

      final first = send();
      await uploadStarted.future;
      final concurrentRetry = send();
      allowUpload.complete();
      final results = await Future.wait([first, concurrentRetry]);

      expect(
        results.map((result) => result.state),
        everyElement(ChatMediaSendState.sent),
      );
      expect(uploadCount, 1);
      expect(insertCount, 1);
    });

    test('existing message reference prevents a second upload', () async {
      final coordinator = ChatMediaSendCoordinator();
      var uploads = 0;
      final result = await coordinator.send(
        clientMessageId: key,
        findExisting: () async => {'id': 'message-1', 'content': path},
        uploadIfMissing: () async {
          uploads++;
        },
        insertMessage: () async => fail('must not insert a duplicate'),
      );

      expect(result.state, ChatMediaSendState.sent);
      expect(result.row?['content'], path);
      expect(uploads, 0);
    });
  });
}

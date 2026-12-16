import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/features/chat/services/chat_typing_event.dart';

void main() {
  group('ChatTypingEvent', () {
    test('accepts only a minimal boolean typing payload', () {
      expect(ChatTypingEvent.decode({'is_typing': true}), isTrue);
      expect(ChatTypingEvent.decode({'is_typing': false}), isFalse);
      expect(ChatTypingEvent.encode(true), {'is_typing': true});
    });

    test('rejects forged identities, message rows, and malformed payloads', () {
      expect(
        ChatTypingEvent.decode({'is_typing': true, 'user_id': 'forged'}),
        isNull,
      );
      expect(
        ChatTypingEvent.decode({
          'id': 'message-id',
          'sender_id': 'forged',
          'content': 'forged message',
        }),
        isNull,
      );
      expect(ChatTypingEvent.decode({'is_typing': 'true'}), isNull);
      expect(ChatTypingEvent.decode(const {}), isNull);
    });

    test('expires stale typing state and resets it across reconnects', () {
      fakeAsync((async) {
        final changes = <bool>[];
        final state = ChatTypingState(
          onChanged: changes.add,
          expiration: const Duration(seconds: 3),
        );

        state.update(true);
        async.elapse(const Duration(seconds: 2));
        state.reset();
        state.update(true);
        async.elapse(const Duration(seconds: 3));

        expect(changes, [true, false, true, false]);
        state.dispose();
      });
    });

    test('rapid typing updates extend the expiration window', () {
      fakeAsync((async) {
        final changes = <bool>[];
        final state = ChatTypingState(
          onChanged: changes.add,
          expiration: const Duration(seconds: 3),
        );

        state.update(true);
        async.elapse(const Duration(seconds: 2));
        state.update(true);
        async.elapse(const Duration(seconds: 2));
        expect(changes, [true]);

        async.elapse(const Duration(seconds: 1));
        expect(changes, [true, false]);
        state.dispose();
      });
    });

    test('dispose cancels typing expiry callbacks', () {
      fakeAsync((async) {
        final changes = <bool>[];
        final state = ChatTypingState(
          onChanged: changes.add,
          expiration: const Duration(seconds: 3),
        );

        state.update(true);
        state.dispose();
        async.elapse(const Duration(seconds: 4));

        expect(changes, [true]);
      });
    });
  });
}

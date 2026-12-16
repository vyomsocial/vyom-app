import 'package:flutter_test/flutter_test.dart';
import 'package:vyom/core/services/database_service.dart';

void main() {
  group('DatabaseService follow stats', () {
    test('only registered VYOM UUIDs can appear in member follow lists', () {
      expect(
        DatabaseService.instance.isFollowableUserId(
          '00000000-0000-0000-0000-000000000701',
        ),
        isTrue,
      );
      expect(
        DatabaseService.instance.isFollowableUserId('barg_creator-1'),
        isFalse,
      );
      expect(DatabaseService.instance.isFollowableUserId('@creator'), isFalse);
    });

    test('parses aggregate counts returned as an RPC table row', () {
      final stats = DatabaseService.parseFollowStatsResponse([
        {'followers': 18, 'following': 7.0},
      ]);

      expect(stats.followers, 18);
      expect(stats.following, 7);
    });

    test('parses persisted follow status and rejects malformed rows', () {
      const targetId = '00000000-0000-0000-0000-000000000701';

      expect(
        DatabaseService.parseFollowStatusResponse([
          {'target_id': targetId},
        ], targetId),
        isTrue,
      );
      expect(DatabaseService.parseFollowStatusResponse([], targetId), isFalse);
      expect(
        () => DatabaseService.parseFollowStatusResponse([
          {'unexpected': targetId},
        ], targetId),
        throwsFormatException,
      );
    });

    test(
      'parses connect privacy, connection, and request direction distinctly',
      () {
        final outgoing = DatabaseService.parseProfileAccessStatusResponse({
          'is_private': true,
          'is_connected': false,
          'request_status': 'pending',
          'request_direction': 'outgoing',
        });
        final incoming = DatabaseService.parseProfileAccessStatusResponse({
          'is_private': true,
          'is_connected': false,
          'request_status': 'pending',
          'request_direction': 'incoming',
        });
        final publicProfile = DatabaseService.parseProfileAccessStatusResponse({
          'is_private': false,
          'is_connected': false,
          'request_status': 'none',
          'request_direction': 'none',
        });

        expect(outgoing.requestDirection, 'outgoing');
        expect(incoming.requestDirection, 'incoming');
        expect(publicProfile.isConnected, isFalse);
        expect(
          DatabaseService.parseProfileAccessStatusResponse({
            'is_private': false,
            'is_connected': true,
            'request_status': 'none',
          }).isConnected,
          isFalse,
        );
        expect(
          () => DatabaseService.parseProfileAccessStatusResponse({
            'is_private': false,
            'is_connected': false,
            'request_status': 'pending',
            'request_direction': 'sideways',
          }),
          throwsFormatException,
        );
      },
    );

    test('connect RPC accepts only confirmed pending or accepted results', () {
      expect(
        DatabaseService.parseConnectRequestResponse({'status': 'pending'})
            .directConnected,
        isFalse,
      );
      expect(
        DatabaseService.parseConnectRequestResponse({
          'status': 'accepted',
          'conversation_id': 'conversation-1',
        }),
        (directConnected: true, conversationId: 'conversation-1'),
      );
      expect(
        () => DatabaseService.parseConnectRequestResponse({'success': true}),
        throwsFormatException,
      );
    });

    test('rejects missing or invalid counts instead of showing zero', () {
      expect(
        () => DatabaseService.parseFollowStatsResponse(const []),
        throwsFormatException,
      );
      expect(
        () => DatabaseService.parseFollowStatsResponse({
          'followers': -1,
          'following': 'not-a-count',
        }),
        throwsFormatException,
      );
    });
  });
}

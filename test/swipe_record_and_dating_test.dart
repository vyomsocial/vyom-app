import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vyom/core/routes/route_names.dart';
import 'package:vyom/core/services/database_service.dart';
import 'package:vyom/features/connections/screens/speed_dating_screen.dart';
import 'package:vyom/features/notifications/models/notification_payload.dart';
import 'package:vyom/features/swipe/models/swipe_profile.dart';
import 'package:vyom/features/swipe/screens/swipe_match_celebration_screen.dart';
import 'package:vyom/features/swipe/screens/vyom_swipe_screen.dart';
import 'package:vyom/features/swipe/services/swipe_dating_service.dart';

class _FakeSwipeDatingService extends SwipeDatingService {
  _FakeSwipeDatingService({required this.onSwipe, List<SwipeProfile>? profiles})
    : _profiles =
          profiles ??
          const [
            SwipeProfile(
              id: '22222222-2222-4222-8222-222222222222',
              name: 'Maya',
              age: 26,
              city: 'Pune',
            ),
          ];

  final Future<SwipeActionResult> Function(String targetId, String action)
  onSwipe;
  final List<SwipeProfile> _profiles;

  @override
  Future<SwipeAccess> ensureAccess() async => const SwipeAccess(
    tier: 'free',
    planActive: false,
    trialActive: true,
    basicSwipesFree: true,
    datingEnabled: true,
    profileDiscoverable: true,
  );

  @override
  Future<SwipePage> loadCandidates({
    int limit = 12,
    DateTime? afterCreatedAt,
    String? afterId,
  }) async => SwipePage(profiles: _profiles);

  @override
  Future<SwipeActionResult> recordSwipe({
    required String targetId,
    bool? liked,
    String? action,
  }) => onSwipe(targetId, action ?? (liked == false ? 'pass' : 'like'));
}

void main() {
  const actorId = '11111111-1111-4111-8111-111111111111';
  const targetId = '22222222-2222-4222-8222-222222222222';
  const conversationId = '33333333-3333-4333-8333-333333333333';

  group('DatabaseService.recordSwipe & SwipeRecordResult', () {
    test('normalizes like, pass, super_like, and superlike actions', () {
      expect(DatabaseService.normalizeSwipeAction('like'), 'like');
      expect(DatabaseService.normalizeSwipeAction('pass'), 'pass');
      expect(DatabaseService.normalizeSwipeAction('super_like'), 'super_like');
      expect(DatabaseService.normalizeSwipeAction('superlike'), 'super_like');
      expect(DatabaseService.normalizeSwipeAction('invalid'), isNull);
    });

    test(
      'parses mutual match and conversation_id from record_swipe RPC',
      () async {
        String? calledRpc;
        Map<String, dynamic>? calledParams;

        final result = await DatabaseService.instance.executeRecordSwipe(
          targetId: targetId,
          action: 'superlike',
          actorId: actorId,
          rpcCaller: (rpcName, params) async {
            calledRpc = rpcName;
            calledParams = params;
            return {
              'action': 'super_like',
              'duplicate': false,
              'matched': true,
              'conversation_id': conversationId,
            };
          },
        );

        expect(calledRpc, 'record_swipe');
        expect(calledParams, {
          'p_target_id': targetId,
          'p_action': 'super_like',
        });
        expect(result.success, isTrue);
        expect(result.matched, isTrue);
        expect(result.conversationId, conversationId);
        expect(result.duplicate, isFalse);
        expect(result.action, 'super_like');
      },
    );

    test('handles repeated swipe idempotently', () async {
      final result = await DatabaseService.instance.executeRecordSwipe(
        targetId: targetId,
        action: 'pass',
        actorId: actorId,
        rpcCaller: (_, _) async => {
          'action': 'pass',
          'duplicate': true,
          'matched': false,
          'conversation_id': null,
        },
      );

      expect(result.success, isTrue);
      expect(result.duplicate, isTrue);
      expect(result.matched, isFalse);
      expect(result.conversationId, isNull);
    });

    test(
      'prevents duplicate in-flight swipe requests for same target',
      () async {
        final completer = Completer<dynamic>();
        var callCount = 0;

        final firstFuture = DatabaseService.instance.executeRecordSwipe(
          targetId: targetId,
          action: 'like',
          actorId: actorId,
          rpcCaller: (_, _) {
            callCount++;
            return completer.future;
          },
        );

        final secondResult = await DatabaseService.instance.executeRecordSwipe(
          targetId: targetId,
          action: 'like',
          actorId: actorId,
          rpcCaller: (_, _) async {
            callCount++;
            return {'matched': false};
          },
        );

        expect(secondResult.success, isFalse);
        expect(secondResult.duplicate, isTrue);
        expect(callCount, 1);

        completer.complete({'matched': false, 'action': 'like'});
        final firstResult = await firstFuture;
        expect(firstResult.success, isTrue);
      },
    );

    test('rejects server PostgrestException and network errors without false success', () async {
      final ageBlocked = await DatabaseService.instance.executeRecordSwipe(
        targetId: targetId,
        action: 'like',
        actorId: actorId,
        rpcCaller: (_, _) async {
          throw const PostgrestException(
            message: 'Dating and matchmaking features are available only to adults aged 18 or older.',
            code: '42501',
          );
        },
      );
      expect(ageBlocked.success, isFalse);
      expect(ageBlocked.matched, isFalse);
      expect(ageBlocked.errorMessage, contains('adults aged 18'));

      final networkFailed = await DatabaseService.instance.executeRecordSwipe(
        targetId: targetId,
        action: 'like',
        actorId: actorId,
        rpcCaller: (_, _) async => throw Exception('SocketException'),
      );
      expect(networkFailed.success, isFalse);
      expect(networkFailed.matched, isFalse);

      final missingConvOnMatch = SwipeRecordResult.fromRpc({
        'matched': true,
        'conversation_id': null,
      }, requestedAction: 'like');
      expect(missingConvOnMatch.success, isFalse);

      final unexpectedConvOnNoMatch = SwipeRecordResult.fromRpc({
        'matched': false,
        'conversation_id': conversationId,
      }, requestedAction: 'like');
      expect(unexpectedConvOnNoMatch.success, isFalse);

      final nonBoolMatched = SwipeRecordResult.fromRpc({
        'matched': 'yes',
        'conversation_id': conversationId,
      }, requestedAction: 'like');
      expect(nonBoolMatched.success, isFalse);
    });
  });

  group('Match Notification & Navigation', () {
    test(
      'maps match notification to chat destination with conversation ID',
      () {
        final matchPayload = NotificationPayload.fromRow({
          'event_type': 'match',
          'entity_id': conversationId,
          'actor_id': targetId,
          'user_id': actorId,
        });

        expect(matchPayload.destination, NotificationDestination.chat);
        expect(matchPayload.entityId, conversationId);
        expect(matchPayload.actorId, targetId);
        expect(matchPayload.fallbackRoute, RouteNames.chats);

        final likePayload = NotificationPayload.fromRow({
          'event_type': 'profile_like',
          'entity_id': targetId,
          'actor_id': targetId,
          'user_id': actorId,
        });
        expect(likePayload.destination, NotificationDestination.profile);
      },
    );

    testWidgets(
      'SwipeMatchCelebrationScreen opens the exact match conversation',
      (tester) async {
        String? pushedRoute;
        Object? pushedArgs;

        await tester.pumpWidget(
          MaterialApp(
            home: const SwipeMatchCelebrationScreen(
              profile: SwipeProfile(id: targetId, name: 'Maya', age: 26),
              conversationId: conversationId,
            ),
            onGenerateRoute: (settings) {
              pushedRoute = settings.name;
              pushedArgs = settings.arguments;
              return MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Chat')),
              );
            },
          ),
        );

        expect(find.text("It's a match!"), findsOneWidget);
        await tester.tap(find.text('Send a message'));
        await tester.pumpAndSettle();

        expect(pushedRoute, RouteNames.chatConversation);
        expect(pushedArgs, isA<Map<String, dynamic>>());
        expect(
          (pushedArgs as Map<String, dynamic>)['conversationId'],
          conversationId,
        );
        expect((pushedArgs as Map<String, dynamic>)['partnerId'], targetId);
      },
    );
  });

  group('VyomSwipeScreen & Speed Dating Isolation', () {
    testWidgets(
      'supports Pass, Super Like, Like and opens match confirmation',
      (tester) async {
        final recordedActions = <String>[];
        final service = _FakeSwipeDatingService(
          onSwipe: (id, action) async {
            recordedActions.add(action);
            return const SwipeActionResult(
              status: 'matched',
              conversationId: conversationId,
              isNewMatch: true,
            );
          },
        );

        await tester.pumpWidget(
          MaterialApp(home: VyomSwipeScreen(service: service)),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Pass'), findsOneWidget);
        expect(find.byTooltip('Super Like'), findsOneWidget);
        expect(find.byTooltip('Like'), findsOneWidget);

        await tester.tap(find.byTooltip('Super Like'));
        await tester.pumpAndSettle();

        expect(recordedActions, ['super_like']);
        expect(find.text("It's a match!"), findsOneWidget);
      },
    );

    testWidgets('handles swipe network error without removing card', (
      tester,
    ) async {
      final service = _FakeSwipeDatingService(
        onSwipe: (_, _) async => throw Exception('Network offline'),
      );

      await tester.pumpWidget(
        MaterialApp(home: VyomSwipeScreen(service: service)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Like'));
      await tester.pumpAndSettle();

      expect(
        find.text('Swipe was not saved. Please try again.'),
        findsOneWidget,
      );
      expect(find.text("It's a match!"), findsNothing);
      expect(find.text('Maya, 26'), findsOneWidget);
    });

    testWidgets('Speed Dating remains an isolated route and screen', (
      tester,
    ) async {
      expect(RouteNames.speedDating, '/speed-dating');
      expect(RouteNames.vyomSwipe, '/vyom-swipe');
      expect(RouteNames.speedDating, isNot(RouteNames.vyomSwipe));

      await tester.pumpWidget(const MaterialApp(home: SpeedDatingScreen()));
      await tester.pump();
      expect(find.byType(SpeedDatingScreen), findsOneWidget);
    });
  });
}

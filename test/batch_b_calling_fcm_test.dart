import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/services/call_push_notification_service.dart';
import 'package:vyom/core/services/storage_media_service.dart';

void main() {
  setUp(() {
    CallPushNotificationService.instance.resetForTesting();
  });

  group('Batch B Calling & FCM Fixes', () {
    test('WebRtcCallController disposes _iceRestartTimer and _statsTimer', () {
      final source = File(
        'lib/features/call/services/webrtc_call_controller.dart',
      ).readAsStringSync();
      final disposeIdx = source.indexOf('void dispose()');
      expect(disposeIdx, greaterThan(-1));
      final disposeBlock = source.substring(disposeIdx);
      expect(disposeBlock.contains('_iceRestartTimer?.cancel();'), isTrue);
      expect(disposeBlock.contains('_statsTimer?.cancel();'), isTrue);
    });

    test(
      'WebRtcCallController dismisses incoming push on missed/failed calls',
      () {
        final source = File(
          'lib/features/call/services/webrtc_call_controller.dart',
        ).readAsStringSync();
        expect(
          source.contains(
            "status == 'cancelled' || status == 'missed' || status == 'failed'",
          ),
          isTrue,
        );
      },
    );

    test('CallForegroundService implements onTaskRemoved cleanup', () {
      final kotlin = File(
        'android/app/src/main/kotlin/com/connect/vyom/CallForegroundService.kt',
      ).readAsStringSync();
      expect(kotlin.contains('override fun onTaskRemoved('), isTrue);
      expect(kotlin.contains('stopSelf()'), isTrue);
    });

    test(
      'Batch B SQL migration locks user pair and allows FCM token reassignment',
      () {
        final sql = File(
          'supabase/migrations/202612071002_batch_b_calling_and_fcm.sql',
        ).readAsStringSync();
        expect(sql.contains('vyom_lock_user_pair_v1'), isTrue);
        expect(sql.contains('ON CONFLICT (token) DO UPDATE'), isTrue);
      },
    );

    test('FCM-01: unregisterTokenForUser unregisters persisted token after cold start and ignores other users', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'vyom_call_push_token': 'fcm-tok-user-a',
        'vyom_call_push_uid': 'user-a',
      });
      final unregistered = <String>[];

      // Different user must not unregister User A's token or clear User A's metadata
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-b',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      expect(unregistered, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('vyom_call_push_uid'), 'user-a');
      expect(prefs.getString('vyom_call_push_token'), 'fcm-tok-user-a');

      // User A cold-start sign-out unregisters persisted token
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      expect(unregistered, ['fcm-tok-user-a']);
      expect(prefs.containsKey('vyom_call_push_token'), isFalse);
    });

    test('FCM-01: missing UID, missing token, and repeated unregister are safe no-ops', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'vyom_call_push_token': 'orphan-token',
      });
      final unregistered = <String>[];

      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: '',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      expect(unregistered, isEmpty);

      // Repeated unregister after already cleared
      SharedPreferences.setMockInitialValues(<String, Object>{
        'vyom_call_push_token': 'tok-1',
        'vyom_call_push_uid': 'user-a',
      });
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (token) async => unregistered.add(token),
      );
      expect(unregistered, ['tok-1']);
    });

    test('FCM-01: offline logout queues token unregister, retries for same user, and preserves new user on account switch', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'vyom_call_push_token': 'fcm-tok-offline',
        'vyom_call_push_uid': 'user-a',
      });
      final retried = <String>[];

      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (_) async => throw Exception('offline'),
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('vyom_pending_unregister_call_push_token'),
        'fcm-tok-offline',
      );

      // Same-user retry succeeds and clears pending queue
      await CallPushNotificationService.instance.unregisterTokenForUser(
        userId: 'user-a',
        rpcUnregister: (token) async => retried.add(token),
      );
      expect(retried, ['fcm-tok-offline']);
      expect(
        prefs.containsKey('vyom_pending_unregister_call_push_token'),
        isFalse,
      );
    });

    test('FCM-01: stale async unregister does not clear newly registered token for User B', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final registered = <String>[];

      await CallPushNotificationService.instance.registerTokenForUser(
        userId: 'user-a',
        token: 'tok-shared',
        rpcRegister: (t) async => registered.add(t),
      );

      final completer = Completer<void>();
      final pendingUnregister = CallPushNotificationService.instance
          .unregisterTokenForUser(
            userId: 'user-a',
            rpcUnregister: (_) => completer.future,
          );

      // While User A's unregister RPC is in-flight, User B logs in and registers a token
      await CallPushNotificationService.instance.registerTokenForUser(
        userId: 'user-b',
        token: 'tok-user-b',
        rpcRegister: (t) async => registered.add(t),
      );

      completer.complete();
      await pendingUnregister;

      expect(
        CallPushNotificationService.instance.registeredUserIdForTest,
        'user-b',
      );
      expect(
        CallPushNotificationService.instance.registeredTokenForTest,
        'tok-user-b',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('vyom_call_push_uid'), 'user-b');
      expect(prefs.getString('vyom_call_push_token'), 'tok-user-b');
    });

    test('STOR-01: StorageMediaService extracts owner ID for chat-media paths', () {
      const url =
          'https://rfqfydxhdubkdyzisgih.supabase.co/storage/v1/object/sign/chat-media/chat/conv-1/user-123/photo.jpg?token=abc';
      expect(StorageMediaService.instance.ownerIdForReference(url), 'user-123');
    });
  });
}

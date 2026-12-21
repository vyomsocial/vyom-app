import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vyom/features/call/services/webrtc_call_controller.dart';

void main() {
  group('BLUETOOTH_CONNECT runtime permission & graceful fallback', () {
    WebRtcCallController makeController() => WebRtcCallController(
      callId: '11111111-1111-4111-8111-111111111111',
      localUserId: '33333333-3333-4333-8333-333333333333',
      remoteUserId: '44444444-4444-4444-8444-444444444444',
      isCaller: true,
      isVideo: false,
    );

    test('returns true when BLUETOOTH_CONNECT is already granted', () async {
      final controller = makeController();
      var requested = false;
      final allowed = await controller.requestBluetoothAudioPermissionIfNeeded(
        isAndroidOverride: true,
        statusReader: () async => PermissionStatus.granted,
        requester: () async {
          requested = true;
          return PermissionStatus.granted;
        },
      );
      expect(allowed, isTrue);
      expect(requested, isFalse);
    });

    test(
      'requests BLUETOOTH_CONNECT when denied and returns granted result',
      () async {
        final controller = makeController();
        var requested = false;
        final allowed = await controller
            .requestBluetoothAudioPermissionIfNeeded(
              isAndroidOverride: true,
              statusReader: () async => PermissionStatus.denied,
              requester: () async {
                requested = true;
                return PermissionStatus.granted;
              },
            );
        expect(requested, isTrue);
        expect(allowed, isTrue);
      },
    );

    test('falls back gracefully without throwing when denied or permanently denied', () async {
      final controller = makeController();
      final denied = await controller.requestBluetoothAudioPermissionIfNeeded(
        isAndroidOverride: true,
        statusReader: () async => PermissionStatus.denied,
        requester: () async => PermissionStatus.denied,
      );
      expect(denied, isFalse);

      var permRequested = false;
      final permDenied = await controller
          .requestBluetoothAudioPermissionIfNeeded(
            isAndroidOverride: true,
            statusReader: () async => PermissionStatus.permanentlyDenied,
            requester: () async {
              permRequested = true;
              return PermissionStatus.denied;
            },
          );
      expect(permDenied, isFalse);
      expect(permRequested, isFalse);
    });

    test('skips request on non-Android platforms', () async {
      final controller = makeController();
      var called = false;
      final allowed = await controller.requestBluetoothAudioPermissionIfNeeded(
        isAndroidOverride: false,
        statusReader: () async {
          called = true;
          return PermissionStatus.granted;
        },
      );
      expect(allowed, isFalse);
      expect(called, isFalse);
    });
  });

  test('website/privacy-policy.html documents verified processors and deletion rights', () {
    final html = File('website/privacy-policy.html').readAsStringSync();
    for (final expected in [
      'Supabase',
      'Cloudflare R2',
      'Google Firebase (FCM)',
      'Google Play',
      'Metered',
      'Geoapify',
      'Resend',
      'Google Gemini / OpenAI',
      'ACCESS_COARSE_LOCATION',
      'Active &amp; Deleted Account Data',
      'Media Files &amp; Backups',
      'Safety &amp; Abuse Reports',
      'Security &amp; Audit Logs',
      'Purchase &amp; Financial Records',
      'delete-account.html',
      'Support@Vyomsocial.com',
      'ChildSafety@Vyomsocial.com',
    ]) {
      expect(html, contains(expected));
    }
  });
}

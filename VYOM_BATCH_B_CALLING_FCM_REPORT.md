# VYOM — Batch B Calling & FCM Remediation Report

Date: 2026-12-07  
Scope: `P1-16`, `P1-17`, `P1-18`, `P2-20`–`P2-25`

## Summary of Changes

| Finding | Status | Implementation |
| --- | --- | --- |
| `P1-16` | Fixed in source & SQL (`SQL NOT DEPLOYED`) | Added `PERFORM public.vyom_lock_user_pair_v1(v_caller_id, p_receiver_id)` inside `vyom_start_call_v1` in [202612071002_batch_b_calling_and_fcm.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071002_batch_b_calling_and_fcm.sql) and added `_isStartingCall` guard in [individual_chat_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/chat/screens/individual_chat_screen.dart). |
| `P1-17` | Fixed in source & SQL (`SQL NOT DEPLOYED`) | Updated `CallPushNotificationService.unregisterCurrentToken()` in [call_push_notification_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/call_push_notification_service.dart) to call `FirebaseMessaging.instance.unregister()` on sign-out and updated `vyom_register_call_push_token_v1` to allow device token reassignment on `ON CONFLICT (token) DO UPDATE`. |
| `P1-18` | Fixed in source | Updated `_handleCallTap()` in [call_push_notification_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/call_push_notification_service.dart) to verify authentication before queueing `_pendingCallId` and use `navigator.popUntil((route) => route.isFirst)` instead of wiping the navigation stack. |
| `P2-20` | Fixed in source (unit tested) | Added `_iceRestartTimer?.cancel()` and `_statsTimer?.cancel()` to `WebRtcCallController.dispose()` in [webrtc_call_controller.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/call/services/webrtc_call_controller.dart). |
| `P2-21` | Fixed in source | Extracted `_applyAudioOutputRouting(bool speakerOn)` in [webrtc_call_controller.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/call/services/webrtc_call_controller.dart) and used it during `start()` so Bluetooth routing is preferred when speakerphone is off. |
| `P2-22` | Fixed in source | Reset `_iceRestartAttempts = 0`, `_stageLocalIceCandidates = false`, and flushed `_sendPendingLocalIceCandidates()` on ICE `Connected`/`Completed` and ICE restart failure in [webrtc_call_controller.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/call/services/webrtc_call_controller.dart). |
| `P2-23` | Fixed in source | Added 4-second timeouts around `_signaling.connect()` and `_signaling.send()` inside `_finish()` in [webrtc_call_controller.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/call/services/webrtc_call_controller.dart) so early failures do not hang teardown. |
| `P2-24` | Fixed in Kotlin source (unit tested) | Added `onTaskRemoved()` override in [CallForegroundService.kt](file:///c:/Users/Administrator/Desktop/Vyom/android/app/src/main/kotlin/com/connect/vyom/CallForegroundService.kt) to stop foreground notification and stop the service when the app task is removed. |
| `P2-25` | Fixed in source (unit tested) | Extended incoming-call push dismissal in [webrtc_call_controller.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/call/services/webrtc_call_controller.dart) to fire on `cancelled`, `missed`, and `failed` when `isCaller`. |

## Verification

- `flutter test --no-pub test/batch_b_calling_fcm_test.dart`: **4/4 passed**.
- SQL migration `202612071002_batch_b_calling_and_fcm.sql`: **RUNTIME NOT VERIFIED** (not deployed to remote).
- Physical Android WebRTC/FCM call verification: **NOT VERIFIED** (no physical device attached).

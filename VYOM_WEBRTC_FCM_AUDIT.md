# VYOM — WebRTC & FCM Calling Audit

**Audit Date:** December 7, 2026  
**Scope:** `lib/features/call/`, `lib/core/services/call_push_notification_service.dart`, `lib/features/main_shell.dart`, `supabase/functions/call-turn-credentials/`, `supabase/functions/send-incoming-call-notification/`, and `202612050001`–`0004`, `202612071002`.

## 1. WebRTC Calling Architecture & Verified Controls
- **Duplicate-Call Lock (`P1-16` — SOURCE VERIFIED):** `202612071002_batch_b_calling_and_fcm.sql:6-101` restores `PERFORM public.vyom_lock_user_pair_v1(v_caller_id, p_receiver_id)` inside `vyom_start_call_v1` (line 49) and enforces `vyom_can_message_user_v1(p_receiver_id)`. Client `IndividualChatScreen._startCall` (`individual_chat_screen.dart:222-290`) debounces with `_isStartingCall`.
- **Signaling & Authorization:** `vyom_update_call_status_v1` (`202612050003:92-194`) derives `auth.uid()` and computes `duration_seconds` server-side. `realtime.messages` restrictive RLS (`202612050001`, `202612050003`, `20261205190000`) and `CallSignalingService` (`call_signaling_service.dart:49-123`) enforce call ID, participant identity, event type, and 256 KB payload cap.
- **TURN Credentials:** `turn_credential_cache` revokes all `anon`/`authenticated` access (`202612050002:16-17`); `call-turn-credentials` verifies participant status before returning cached TURN credentials.
- **ICE Restart, Bluetooth & Cleanup:** `WebRtcCallController` (`webrtc_call_controller.dart:564-676, 774-789, 882-933`) handles ICE restart (max 2 attempts), Bluetooth routing (`Permission.bluetoothConnect` + `setSpeakerphoneOnButPreferBluetooth`), foreground service (`CallForegroundService.kt` with `onTaskRemoved`), and disposes all 7 timers, peer connection, tracks, and renderers.

## 2. FCM Notifications & Remaining Gaps
- **Multi-Account Token Collision (`P1-17` — SOURCE VERIFIED):** `vyom_register_call_push_token_v1` (`202612071002:110-135`) reassigns `user_id` on `ON CONFLICT (token) DO UPDATE`, and `AuthService.signOut()` (`auth_service.dart:157`) calls `unregisterCurrentToken()`.
- **Call Tap Navigation (`P1-18` — SOURCE VERIFIED):** `CallPushNotificationService._handleCallTap` (`call_push_notification_service.dart:216-223`) verifies `auth.currentUser != null`, sets `_pendingCallId`, and uses `popUntil((route) => route.isFirst)` instead of wiping the navigation stack.
- **`[FCM-01]` P2 — Cold-Start Sign-Out Token Skip & Lifecycle Race (SOURCE VERIFIED):**
  - `CallPushNotificationService.unregisterCurrentToken()` (`call_push_notification_service.dart:248`) only calls the unregister RPC when `_registeredUserId == userId && _registeredToken != null`. Signing out before `_registerToken` finishes leaves the server row until next login.
  - `MainShell._handleIncomingCallRows` (`main_shell.dart:187`) skips showing the incoming call dialog if `lifecycleState != AppLifecycleState.resumed`, relying on `didChangeAppLifecycleState(resumed)` (`86-88`).
- **Physical Device Verification Gap:** Two-device real-world audio/video WebRTC calls, NAT/TURN traversal, network handoff, Bluetooth headset switching, and background/killed-state FCM wakeup are **NOT VERIFIED** (no physical Android device tests executed).

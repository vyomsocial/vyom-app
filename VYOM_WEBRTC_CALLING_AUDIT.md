# VYOM — WebRTC Calling Audit

**Audit Date:** December 7, 2026  
**Architecture:** Pure WebRTC (`flutter_webrtc: 1.7.0`), private Supabase Realtime (`vyom_call:<uuid>`), Metered TURN (`call-turn-credentials` Edge Function).  
**Physical-Device Status:** **NOT VERIFIED** — Real-device audio/video, NAT traversal, network switching, and Bluetooth routing have not been tested on hardware.

---

## 1. Verified Security Controls
- **Signaling Authorization (`202612050001`, `202612050003`, `20261205190000`, `20261205161600`):** `realtime.messages` restrictive policies enforce `private = true`, `vyom_call:<uuid>` topic matching an active call, participant identity, `vyom_can_message_user_v1`, and per-role `event_type` allowlists.
- **TURN Credential Security (`call-turn-credentials/index.ts`, `202612050002`):** `turn_credential_cache` has RLS enabled and is revoked from `anon`/`authenticated`; Edge Function verifies JWT, participant status, call window, and uses `constantTimeEquals` for `TURN_ROTATOR_SECRET`. No TURN credentials exist in `lib/`.
- **3-Hour Max Call Duration:** Enforced client-side (`call_duration_policy.dart`) and server-side (`vyom_update_call_status_v1`, `pg_cron`).

---

## 2. Open Calling & Call-Notification Issues
- **`P1-16` (High):** `vyom_start_call_v1` (`20261205161600:739-831`) omitted `pg_advisory_xact_lock`, and `IndividualChatScreen._startCall()` (`individual_chat_screen.dart:219-283`) has no tap debounce, allowing concurrent duplicate calls.
- **`P1-17` (High):** FCM token collision / offline logout leak (`202612050003:224-235`, `call_push_notification_service.dart:250-264`).
- **`P1-18` (High):** Notification tap (`call_push_notification_service.dart:218-231`) wipes active navigation stack (`pushNamedAndRemoveUntil`) and has a cold-start lifecycle race.
- **`P2-20`:** `WebRtcCallController.dispose()` (`webrtc_call_controller.dart:908-922`) omits `_iceRestartTimer?.cancel()` and `_statsTimer?.cancel()`.
- **`P2-21`:** `start()` (`line 139-140`) calls `Helper.setSpeakerphoneOn(false)` instead of `setSpeakerphoneOnButPreferBluetooth()`.
- **`P2-22`:** ICE restart (`lines 450-503, 566-628`) keeps `_remoteDescriptionSet = true` and never resets `_iceRestartAttempts` after reconnect.
- **`P2-23`:** Early `start()` failure (`lines 193-197, 814-817`) triggers `_finish(..., sendSignal = true)`, blocking up to 15s.
- **`P2-24`:** `CallForegroundService` (`AndroidManifest.xml:66-70`, `CallForegroundService.kt`) uses `stopWithTask="false"` without `onTaskRemoved()`.
- **`P2-25`:** `dismiss` push not sent on `missed`/`failed` calls (`lines 838-849`).
- **`P3-04`, `P3-05`:** Async `RTCVideoRenderer` mutation in `_releaseMedia()`; missing GSM/carrier call audio-focus listener.

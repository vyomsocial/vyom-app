# VYOM — WebRTC, Calling & FCM Security Verification

**Verification Date:** December 6, 2026  
**Real-Device Status:** **NOT VERIFIED** — No physical two-device Android/network testing was performed.

---

## 1. Verified Security Controls (Unchanged in Batch 1 & 2)

- **STUN/TURN Credential Security (`supabase/functions/call-turn-credentials/index.ts`, `202612050002`):**
  - `turn_credential_cache` has RLS enabled and is revoked from `anon`/`authenticated`.
  - Edge Function requires valid Supabase JWT, validates `callId` UUID, checks `calls` via `userClient`, enforces `ringing` (<45s) or `accepted` (<3h), and uses `constantTimeEquals` for `TURN_ROTATOR_SECRET`. No TURN secrets are in `lib/`.
- **Realtime Signaling Authorization (`202612050001`, `202612050003`, `20261205190000`, `20261205161600`):**
  - `realtime.messages` restrictive policies require `private = true`, `vyom_call:<uuid>` topic matching an active call where `auth.uid()` is `caller_id` or `receiver_id`, `vyom_can_message_user_v1` (block/privacy checks), and per-role `event_type` allowlists. Cannot be abused to impersonate or join another user's call.
- **3-Hour Max Call Duration (`call_duration_policy.dart`, `202612050003`):** Enforced both client-side and server-side.
- **Batch 2 Impact Check:** Removing advisory locks from `vyom_can_message_user_v1` (`202612061001`) improves `realtime.messages` and `calls` `SELECT` performance without weakening block enforcement.

---

## 2. Remaining WebRTC & FCM Vulnerabilities

1. **`P1-16` (High — Remaining): Duplicate / Simultaneous Call Race**
   - `20261205161600:739-831` replaced `vyom_start_call_v1` without `pg_advisory_xact_lock`, and `IndividualChatScreen._startCall()` (`individual_chat_screen.dart:219-283`) has no tap debounce.
2. **`P1-17` (High — Remaining): FCM Multi-Account Token Collision & Offline Logout Leak**
   - `vyom_register_call_push_token_v1` (`202612050003:224-235`) rejects re-binding a token owned by another `user_id`; `unregisterCurrentToken()` (`call_push_notification_service.dart:250-264`) requires in-memory `_registeredToken`; `AuthService.signOut()` ignores offline unregister failures.
3. **`P1-18` (High — Remaining): Notification Tap Stack Wipe & Cold-Start Race**
   - `_handleCallTap()` (`call_push_notification_service.dart:218-231`) calls `pushNamedAndRemoveUntil(RouteNames.mainShell, (_) => false)` and queues `_pendingCallId` before checking `currentUser == null`.
4. **Medium & Low Remaining Items:**
   - `P2-15`: `send-incoming-call-notification` `action: 'dismiss'` lacks dispatch rate limit.
   - `P2-20`–`P2-25`: Leaked `_iceRestartTimer`/`_statsTimer` in `WebRtcCallController.dispose()`, Bluetooth not preferred on voice call start, ICE restart candidate ordering & un-reset attempt cap, 15s hang on early `start()` failure, `CallForegroundService` `stopWithTask="false"` without `onTaskRemoved()`, and `missed`/`failed` calls not sending `dismiss` push.
   - `P3-04`–`P3-06`: Async `RTCVideoRenderer` mutation in `_releaseMedia()`, missing GSM/carrier audio-focus listener, unclosed `response.body` in FCM Edge Function.

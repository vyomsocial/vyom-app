# VYOM — Two-Physical-Device Android QA Checklist

**Package:** `com.connect.vyom`  
**Supabase Project:** `rfqfydxhdubkdyzisgih`

## Pre-Conditions
- Fresh signed release APK/AAB built from latest `main` (after PR #5 merge) using `android/app/upload-keystore.jks` (`upload` alias).
- Installed on **Device A** and **Device B** (two physical Android phones on separate networks: e.g., Wi-Fi + 4G/5G).
- Both accounts verified 18+ (`account_eligibility = 'eligible_adult'`).

## Test Checklist (12 Cases)

| # | Test Case | Expected Result | DB / Log Verification | Status |
|---|---|---|---|---|
| 1 | Login and authentication on both devices | Both devices sign in and register FCM tokens | `SELECT user_id, platform, updated_at FROM public.call_push_tokens;` (2 rows) | Pending |
| 2 | Mutual Swipe -> FCM match notification | Device A & B both receive `dating_match` push & in-app `match_created` | `SELECT event_type, entity_id, read_at FROM public.user_notifications WHERE event_type = 'match_created';` | Pending |
| 3 | Incoming voice call notification | Device B rings when Device A starts a voice call (foreground & background) | `SELECT id, call_type, status FROM public.calls ORDER BY created_at DESC LIMIT 5;` | Pending |
| 4 | Incoming video call notification | Device B rings with video call UI when Device A starts a video call | Verify `calls.call_type = 'video'` | Pending |
| 5 | Voice call connect, mute, speaker, disconnect | Bidirectional audio connects; mute & speaker toggle work; clean hangup | Verify `calls.status = 'ended'` and `duration_seconds > 0` | Pending |
| 6 | Video call connect, camera switch, camera off, disconnect | Bidirectional video connects; front/back camera switch & video mute work | Verify clean WebRTC peer teardown | Pending |
| 7 | App background and foreground call handling | Incoming call wakes/notifies when app is backgrounded/locked | Android notification channel `vyom_incoming_calls` | Pending |
| 8 | Network interruption and reconnection | Toggle Wi-Fi/mobile data mid-call; media recovers or ends cleanly | Check `calls` state & no frozen UI | Pending |
| 9 | TURN fallback for restrictive networks | Call connects across symmetric NAT / mobile carrier using Metered TURN | `SELECT count(*) FROM public.turn_credential_cache;` | Pending |
| 10 | Play Billing license test purchase | Internal testing track + license tester purchases `vyom_premium` / credits | `SELECT * FROM public.play_purchase_records ORDER BY created_at DESC LIMIT 5;` | Pending |
| 11 | Purchase restoration | Reinstall/restore purchases restores active entitlement | `vyom_get_my_entitlement_v1()` returns active tier | Pending |
| 12 | Subscription entitlement sync | RTDN renewal/cancel/refund updates `user_entitlements` idempotently | `SELECT * FROM public.user_entitlements;` matches Play state | Pending |

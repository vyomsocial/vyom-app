# VYOM — Master Findings Register

**Audit Date:** December 7, 2026  

## 1. Previously Fixed Issues — Verification Status
| Prior ID | Feature | Current Verification Status | Evidence |
|---|---|---|---|
| `P0-01`, `P1-05`, `SQL-01`, `SQL-02` | Community Join Requests | **SOURCE VERIFIED** (Needs DB Runtime) | `202612061001:5-77`, `202612061002:6-35` |
| `P0-02` | Discover Pagination | **AUTOMATED TEST VERIFIED** | `database_service.dart:97-189`, `batch1_batch2_regression_test.dart` |
| `P1-01` | Demo Bypass & Route Guards | **AUTOMATED TEST VERIFIED** | `welcome_screen.dart:298`, `app_routes.dart:93-126` |
| `P1-02` | Secure Session Storage | **AUTOMATED TEST VERIFIED** | `secure_local_storage.dart`, `auth_service.dart:72`, `batch_a_security_test.dart` |
| `P1-03` | Password Recovery | **AUTOMATED TEST VERIFIED** | `auth_service.dart:84-98`, `reset_password_screen.dart` |
| `P1-04`, `P2-07` | Android R8 & `allowBackup` | **AUTOMATED TEST VERIFIED** | `build.gradle.kts:80-85`, `AndroidManifest.xml:28-29`, `batch_g_android_release_test.dart` |
| `P1-06`, `P1-07`, `P1-08` | Follows, Nearby RPCs, Read Locks | **SOURCE VERIFIED** (Needs DB Runtime) | `202612061001:69-395` |
| `P1-13`, `NEW-04` | Onboarding Legal & Help Center | **AUTOMATED TEST VERIFIED** | `step01_account_setup_screen.dart:404,412`, `help_center_screen.dart:133-175` |
| `P1-14`, `NEW-01`, `NEW-02` | Controller Disposals & `mounted` | **SOURCE VERIFIED** | `vibe_screen.dart:1131`, `step11_photos_screen.dart:127,386`, `profile_screen.dart:396` |
| `P1-15` | Swallowed Errors (Social Screens) | **SOURCE VERIFIED** | `community_screen.dart:187`, `double_date_screen.dart:51`, `mystery_match_screen.dart:56` |
| `P1-16`, `P1-17`, `P1-18` | Call Lock, FCM Token & Tap Nav | **AUTOMATED TEST VERIFIED** | `202612071002`, `call_push_notification_service.dart:216-223`, `batch_b_calling_fcm_test.dart` |

## 2. Open Confirmed Findings
| ID | Severity | Feature | Exact Location | Root Cause | Verification |
|---|---|---|---|---|---|
| `P0-03` | **P0** | Subscriptions / Billing | `pubspec.yaml`, `verify-play-purchase/index.ts:128-134`, `paywall_screen.dart:93` | No Play Billing SDK; Edge Function returns `503` stub | SOURCE VERIFIED |
| `SEC-01` | **P1** | Places / Client Security | `geoapify_place_service.dart:164-167` | Hardcoded Google Places API key fallback in Dart source | SOURCE VERIFIED |
| `P1-09` | **P1** | Storage (`photos` DELETE) | `202612071001:6-18`, `202612060001:790-802` | `RESTRICTIVE` delete guard exists with no `PERMISSIVE` `FOR DELETE` policy for `photos` | SOURCE VERIFIED |
| `P1-10` | **P1** | Migrations | `202612030001_chat_partner_profiles_rpc.sql`, `202612030001_fix_personality_source_answers_hash_default.sql` | Duplicate `202612030001` prefix unresolved | SOURCE VERIFIED |
| `RLS-02` | **P1** | Community Chat RLS | `202612071003:76-111` | `community_messages` SELECT/INSERT omit `cm.status = 'active'` | SOURCE VERIFIED |
| `RLS-03` | **P1** | Stories RLS | `202612071003:26-41` | `stories_select_active` omits `is_private`/`is_suspended`/`is_incognito` checks | SOURCE VERIFIED |
| `RLS-04` | **P1** | Chat Media Storage RLS | `202612071003:155-168` | `vyom_chat_media_select_v1` omits `vyom_can_message_user_v1` block check | SOURCE VERIFIED |
| `P1-11` | **P1** | Architecture | `database_service.dart` (4,968 lines) | Monolithic service without repository/state-management separation | SOURCE VERIFIED |
| `EDGE-01` | **P2** | Edge Functions | `call-turn-credentials:4-9`, `ai-wingman:82`, `send-incoming-call-notification:267` | Wildcard CORS, missing rate limits / body limits, unthrottled `dismiss` | SOURCE VERIFIED |
| `EDGE-02` | **P2** | AI Wingman | `ai-wingman/index.ts:107-118` | Unescaped delimiter tags & API key in URL query param | SOURCE VERIFIED |
| `AUTH-01` | **P2** | Account Switching | `profile_service.dart:26-39`, `ai_consent_manager.dart:11-39`, `billing_service.dart:25-48` | In-memory singleton caches not cleared on `AuthService.signOut()` | SOURCE VERIFIED |
| `AUTH-02` | **P2** | Onboarding Sign-Up | `step01_account_setup_screen.dart:155-188` | Ignores `response.session == null` when email confirmation is required | SOURCE VERIFIED |
| `SEC-02` | **P2** | Client Logging | `lib/main.dart:80-83` | `debugPrint` active in release mode & raw `_initializationError` shown in UI | SOURCE VERIFIED |
| `FCM-01` | **P2** | Call Push | `call_push_notification_service.dart:248`, `main_shell.dart:187` | Cold-start sign-out skips token RPC; incoming call dialog lifecycle check | SOURCE VERIFIED |
| `STOR-01` | **P2** | Storage Cleanup/Parse | `account_deletion.ts:124-139`, `storage_media_service.dart:138-151` | Legacy `chat_<uid>_*` prefix omitted; `_ownerId` lacks `chat-media` branch | SOURCE VERIFIED |
| `P1-19` | **P2** | Realtime Unread | `main_shell.dart:353-372` | Unfiltered `messages` listener & uncancelled local `unreadDebounce` | SOURCE VERIFIED |
| `UI-01` | **P2** | Theme Contrast | `vibe_screen.dart`, `discover_screen.dart`, etc. (25+ files) | Hardcoded `Colors.white` / `Colors.black` | SOURCE VERIFIED |
| `TEST-01` | **P2** | pgTAP Coverage | `supabase/tests/*.sql` | Missing assertions for `202612061002` and `202612071001`–`1005` | SOURCE VERIFIED |
| `AUTH-03` | **P3** | Auth Policy & Links | `email_auth_bottom_sheet.dart:506`, `AndroidManifest.xml:55-66` | 6-char vs 8-char password minimum; custom-scheme deep links without App Links | SOURCE VERIFIED |
| `UI-02` | **P3** | Branding | `lib/` | "Made in India" branding not implemented | SOURCE VERIFIED |
| `PERF-02` | **P3** | Error Telemetry | `database_service.dart` | 20+ empty `catch (_) {}` blocks | SOURCE VERIFIED |
| `ANDROID-01` | **P3** | Gradle Config | `android/app/build.gradle.kts:55` | Template `TODO` comment remains | SOURCE VERIFIED |

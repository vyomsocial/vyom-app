# VYOM — Complete Production Readiness, Security & Quality Audit

**Audit Date:** December 6, 2026  
**Audit Type:** Exhaustive, Read-Only Production Readiness, Security, Architecture & Quality Audit  
**Target Platform:** Android (`com.connect.vyom`), Flutter / Dart + Supabase + Pure WebRTC + Metered TURN + Firebase Cloud Messaging  
**Production Readiness Verdict:** **NOT READY — Critical blockers exist.**

---

## 1. Executive Summary

This report presents an independent, read-only audit of the **VYOM** social discovery and dating application across its Flutter client, Android native/release configuration, Supabase PostgreSQL migrations and RLS policies, Supabase Storage, Edge Functions, Pure WebRTC calling stack, and Firebase Cloud Messaging (FCM) integration.

While VYOM contains substantial production-grade engineering in several areas—specifically its WebRTC server-side call state machine, restrictive `realtime.messages` policies, authenticated Edge Functions with constant-time secret comparison, PKCE authentication, and `delete-account` Storage/token cleanup—**the application is not ready for public production release**.

### Key Blockers
1. **Critical Authorization Flaw (`P0-01`):** `public.community_join_requests` has an `UPDATE` RLS policy (`community_join_requests_update`) with no `WITH CHECK` clause, allowing any applicant to self-approve their own pending join request (`status = 'accepted'`) via PostgREST.
2. **Unbounded Full-Table Feed Query (`P0-02`):** `DatabaseService.fetchDiscoverProfiles()` queries `discoverable_profiles_v2` without `.limit()` or `.range()`, creating an immediate OOM/latency bottleneck as user count grows.
3. **Unimplemented Monetization (`P0-03`):** Paywall and subscription tiers are explicitly stubbed (`"Coming Soon"`) with no Google Play Billing or server-side receipt verification.
4. **High-Severity Client & Auth Gaps (`P1`):** A production-visible `"Explore App Demo Directly →"` auth bypass on `WelcomeScreen`, missing route guards in `AppRoutes`, plaintext `SharedPreferences` session storage (despite `flutter_secure_storage` in `pubspec.yaml`), an incomplete password recovery flow (no `passwordRecovery` listener or password update screen), and disabled R8/ProGuard minification in Android release builds.
5. **High-Severity Backend & Calling Gaps (`P1`):** `user_follows` and `nearby_*` RPCs lack block-aware filtering; `vyom_start_call_v1` dropped its `pg_advisory_xact_lock` in a later migration; FCM token registration blocks subsequent users on the same device if the prior user signed out offline; and two SQL migrations share version prefix `202612030001`.

---

## 2. Project Architecture Overview

| Layer | Technology / Implementation |
|---|---|
| **Frontend** | Flutter (Dart SDK `^3.13.0`), `StatefulWidget.setState()`, `ValueNotifier`, singleton services |
| **Navigation** | Named routes via `AppRoutes.onGenerateRoute` (`lib/core/routes/app_routes.dart`), 6-tab `IndexedStack` in `MainShell` |
| **Backend / DB** | Supabase (PostgreSQL, PostgREST, Supabase Auth with PKCE, Supabase Storage, Supabase Realtime) |
| **Serverless** | 4 Deno Edge Functions (`ai-wingman`, `call-turn-credentials`, `delete-account`, `send-incoming-call-notification`) |
| **Calling** | Pure WebRTC (`flutter_webrtc: 1.7.0`), private Supabase Realtime broadcast (`vyom_call:<uuid>`), Metered TURN |
| **Push Notifications** | `firebase_core`, `firebase_messaging`, `flutter_local_notifications`, `CallForegroundService` (Kotlin) |
| **Target Platform** | Android (`com.connect.vyom`, Kotlin `2.2.20`, AGP `8.11.1`, Gradle `8.14`) |

---

## 3. Project Inventory

Measured directly from the workspace on December 6, 2026:

| Component | Count / Details |
|---|---|
| **Flutter Application Source (`lib/`)** | **201** `.dart` files |
| **Flutter Test Suite (`test/`)** | **23** `.dart` test files (**94** test cases executed) |
| **SQL Migrations (`supabase/migrations/`)** | **36** `.sql` files (note: `202612030001` prefix is duplicated) |
| **Database Tests (`supabase/tests/`)** | **1** pgTAP file (`chat_authorization.test.sql`, 87 assertions; not executed) |
| **Supabase Edge Functions (`supabase/functions/`)** | **4** functions (`ai-wingman`, `call-turn-credentials`, `delete-account`, `send-incoming-call-notification`) + `_shared` |
| **Android Native Kotlin (`android/app/src/main/kotlin/`)** | **2** files (`MainActivity.kt`, `CallForegroundService.kt`) |
| **Version (`pubspec.yaml`)** | `1.0.2+3` |

---

## 4. Security Audit

### 4.1 Secret Management & Client Exposure
- **Verified Clean:** No Supabase `service_role` key, private key (`BEGIN PRIVATE KEY`), or hardcoded AI provider secret (`sk-...`) was found in `lib/` or `assets/`.
- `lib/core/constants/supabase_constants.dart:6-24` contains only the public Supabase URL, `anon` JWT, `publishableKey`, public Google OAuth client IDs, and redirect URI.
- Third-party API keys (`OMNI_API_KEY`, `GEOAPIFY_API_KEY`, `GOOGLE_PLACES_API_KEY`) are read via `String.fromEnvironment(...)` (`lib/core/ai/ai_providers.dart:16`, `lib/features/date_planner/services/geoapify_place_service.dart:163-165`).
- Local sensitive files (`android/key.properties`, `android/app/upload-keystore.jks`, `.env`, `.geoapify.json`, `android/app/google-services.json`) are excluded in `.gitignore` / `android/.gitignore`, though the workspace root is not currently initialized as a Git repository.

### 4.2 Authentication & Session Security
- **Strengths:** `AuthService.initialize()` (`lib/core/services/auth_service.dart:57-59`) enforces `AuthFlowType.pkce`; Google Sign-In (`lines 90-113`) uses `google_sign_in` with `serverClientId` and exchanges ID tokens via `signInWithIdToken`.
- **Weaknesses:**
  - **Auth Bypass (`P1-01`):** `WelcomeScreen` (`lib/features/auth/screens/welcome_screen.dart:294-307`) exposes `'Explore App Demo Directly →'` in production without `kDebugMode`, and `AppRoutes.onGenerateRoute` (`lib/core/routes/app_routes.dart:79-441`) has no authentication guard.
  - **Plaintext Token Storage (`P1-02`):** `flutter_secure_storage: ^9.2.2` is declared in `pubspec.yaml:52` (and claimed in `codex_screen.dart:220`), but is never imported or wired into `Supabase.initialize()`. Session JWTs and refresh tokens remain in plaintext `SharedPreferences`, compounded by Android `allowBackup` defaulting to `true` (`P2-07`).
  - **Incomplete Password Reset (`P1-03`):** `AuthService.sendPasswordReset()` sends a `com.connect.vyom://login-callback` link, but no code handles `AuthChangeEvent.passwordRecovery` or calls `updateUser(UserAttributes(password: ...))`.
  - **User Enumeration & Error Leakage (`P2-09`):** `email_auth_bottom_sheet.dart:111-120,153-160` exposes raw `AuthException.message` and differentiates reset failures vs successes.

### 4.3 Edge Functions Security
- **Strengths:** All 4 Edge Functions verify caller JWTs via `userClient.auth.getUser(token)`, use `AbortSignal.timeout`, and return sanitized errors without leaking secrets. `call-turn-credentials` uses constant-time comparison (`constantTimeEquals`) for `x-turn-rotator-secret`. `delete-account` deletes Storage objects before `call_push_tokens` and `auth.users`.
- **Weaknesses:**
  - **`ai-wingman` (`P2-14`):** Interpolates caller `body.context` (up to 2,000 chars) directly into `systemContext` (prompt injection), lacks per-user rate limiting, and passes `GEMINI_API_KEY` via `?key=` query string instead of `x-goog-api-key` header.
  - **`send-incoming-call-notification` (`P2-15`):** `action: 'dismiss'` lacks a dispatch lease/rate limit (unlike `action: 'notify'`).
  - **`delete-account` & `call-turn-credentials` (`P2-16`):** Lack per-user rate limiting and recent-auth checks (for account deletion); all 4 functions use `Access-Control-Allow-Origin: *`.

---

## 5. Supabase and RLS Audit

### 5.1 Confirmed RLS & Policy Findings
- **Critical (`P0-01`):** `public.community_join_requests` (`supabase/migrations/202612020004_community_circles_geo_admin.sql:37,77-92`) has `community_join_requests_update` without a `WITH CHECK` clause, allowing any applicant to `UPDATE` their own row to `status = 'accepted'`.
- **High (`P1-05`):** `community_join_requests_insert` (`lines 57-75`) does not enforce `status = 'pending'`.
- **High (`P1-06`):** `public.user_follows` (`202612010002_user_follows.sql:11,21-50`) grants `INSERT`/`UPDATE`/`DELETE` to `authenticated` without checking blocks or private-profile approval, and allows mutating `target_id`/`created_at` on `UPDATE`.
- **High (`P1-07`):** `nearby_profiles_v1`, `nearby_community_posts_v1`, and `nearby_vyom_reels_v1` (`202605120001_nearby_discovery.sql`, `202612030006_nearby_profiles_include_official_premium.sql`) are `SECURITY DEFINER` RPCs that do not exclude blocked pairs (`explore_user_controls`). `nearby_profiles_v1` also omits `is_current_member_active()`, `age >= 18`, and `profile_visibility.discoverability`.
- **High (`P1-08`):** `vyom_can_message_user_v1` (`20261205161600_p0_chat_block_authorization.sql:178-201`) acquires 3 `pg_advisory_xact_lock` locks on every invocation, including inside `SELECT` RLS policies (`conversations`, `messages`, `realtime.messages`, `storage.objects`) and `STABLE` RPC `get_chat_partner_profiles_v1`, risking lock contention/deadlocks under concurrent reads.
- **Medium (`P2-01`–`P2-06`):**
  - `discoverable_profiles_v2` lacks `security_invoker = true` and block filtering.
  - `delete_conversation_messages_v1`, `set_conversation_auto_delete_v1`, and `purge_expired_messages_v1` lack `vyom_can_message_user_v1` checks, allowing a blocked user to purge the other party's chat history.
  - `calls_read_participant` (`202612050001`) remains readable after blocking.
  - `apply_to_community_v1` (`202612020004`) trusts client-supplied `p_user_lat`, `p_user_lon`, and `p_user_country`.

### 5.2 Storage Bucket Audit
- **High (`P1-09`):** `vyom_photos_media_delete_guard_v1` (`202612060001_profile_media_storage_security.sql:825-837`) blocks owners from deleting their own legacy private profile photos indexed in `vyom_private_profile_media_objects`.
- **Medium (`P2-04`):** `vyom_photos_public_read_v1` (`lines 561-567`) allows `anon` reads on `photos` for `community_posts.is_private` and `vyom_reels.is_private` media because only `profiles`/`profile_media` are tracked as private.
- **Medium (`P2-05`):** `verification-docs` bucket (`202611280003`, `20261205195000`) has no `file_size_limit`.
- **Medium (`P2-06`):** Legacy `chat/chat_<uid>_*` paths trigger `strpos(m.content, p_object_name) > 0` scans across `public.messages` and are not cleaned up by `delete-account`.

---

## 6. Database and Migration Audit

### 6.1 Verified from Source
- **Duplicate Migration Version (`P1-10`):** Both `202612030001_chat_partner_profiles_rpc.sql` and `202612030001_fix_personality_source_answers_hash_default.sql` share version `202612030001`.
- **Orphaned Table Rows (`P3-01`):** `vyom_private_profile_media_objects` (`202612060001:8-14`) has no `ON DELETE CASCADE` FK to `auth.users` or `profiles`.
- **Search Path (`P3-02`):** `vyom_haversine_km` (`202612020004:94-117`) lacks `SET search_path = ''`.
- **Positive:** `calls`, `turn_credential_cache`, `turn_credential_rotation_control`, `call_push_tokens`, `call_push_notification_dispatches`, `explore_user_controls`, `friend_requests` (post-`20261205161600`), and `verification_submissions` have strict RLS and `SECURITY DEFINER` RPCs with `SET search_path = ''`.

### 6.2 Potential Migration Risks (Fresh Database / CI)
1. **Missing Base `CREATE TABLE` Migrations:** `profiles`, `conversations`, `messages`, `communities`, `community_members`, `community_posts`, `community_polls`, `community_events`, `community_event_rsvps`, `community_post_comments`, `community_post_likes`, `secret_crushes`, `trusted_contacts`, `vyom_reels`, and `admin_audit_logs` are referenced/altered without `CREATE TABLE` statements in `supabase/migrations/`.
2. **Fresh DB Failures:** `202612030001_fix_personality_source_answers_hash_default.sql` alters `personality_profiles.source_answers_hash` (never created in `202612020006`/`202612020007`), and `202612060001` references `public.profiles.cover_url` (not created in migrations).
3. **`pg_cron` Dependency:** `202612050003:367-409` schedules `vyom-enforce-call-duration` via `pg_cron`, which will fail in environments without `pg_cron`.

### 6.3 Requires Remote Database Verification
- Actual RLS enablement, policies, and column-level `UPDATE` grants on tables created outside `supabase/migrations/` (especially `profiles`, `conversations`, `messages`, `communities`, `vyom_reels`).
- Definitions and grants of `discoverable_profiles_v2`, `is_current_member_active()`, `is_active_discoverable_auth_profile()`, `is_community_member()`, and `admin_has_permission()`.
- Which `202612030001_*` migration(s) are recorded in `supabase_migrations.schema_migrations`.

---

## 7. Flutter Code Quality Audit

- **Architecture (`P1-11`, `P1-12`):** No structured state management (Riverpod/Bloc/Provider); `DatabaseService` (`lib/core/services/database_service.dart`, 4,880 lines) is a monolithic god-object mixing Supabase queries, RPCs, `SharedPreferences`, and DTO mapping.
- **Stubbed Features (`P0-03`, `P1-13`, `P2-17`–`P2-19`):**
  - `paywall_screen.dart` and `subscription_tiers_screen.dart` are `"Coming Soon"` stubs (plus hardcoded `Colors.white` / `Colors.white24` dark-mode UI bug in `subscription_tiers_screen.dart:104,155`).
  - `step01_account_setup_screen.dart:388-402` has dead `() {}` callbacks on Terms of Service and Privacy Policy links, and simulated username checks (`lines 95-103`).
  - `travel_mode_screen.dart:67-118` persists trips only locally to `SharedPreferences`.
  - Duplicate onboarding flows (`OnboardingFlowScreen` and `CreateProfileWizardScreen`) both exist in `app_routes.dart`.
  - `MockRepository` (`lib/repositories/mock_repository.dart:8`) is dead code.
- **Memory Leaks & Error Handling (`P1-14`, `P1-15`):**
  - `vibe_screen.dart:943-944` leaks a `TextEditingController` in `_openCommentsSheet()`.
  - Multiple screens (`profile_screen.dart:176`, `vibe_screen.dart:650-655`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364`) swallow exceptions silently without error/retry UI.

---

## 8. WebRTC and Calling Audit

- **Verified Controls:** Server-enforced call state transitions (`vyom_start_call_v1`, `vyom_update_call_status_v1`), strict `realtime.messages` broadcast authorization, authenticated `call-turn-credentials` Edge Function with Metered TURN caching, and 3-hour max call duration enforcement (`call_duration_policy.dart` + `pg_cron`).
- **Confirmed Issues:**
  - **Duplicate Call Race (`P1-16`):** `20261205161600_p0_chat_block_authorization.sql:739-831` replaced `vyom_start_call_v1` **without** the `pg_advisory_xact_lock` calls from `202612050003:35-40`, and `IndividualChatScreen._startCall()` lacks an in-flight debounce.
  - **Leaked Timers (`P2-20`):** `WebRtcCallController.dispose()` (`webrtc_call_controller.dart:908-922`) omits `_iceRestartTimer?.cancel()` and `_statsTimer?.cancel()`.
  - **Bluetooth Routing (`P2-21`):** `start()` calls `Helper.setSpeakerphoneOn(isSpeakerOn)` instead of `Helper.setSpeakerphoneOnButPreferBluetooth()` and does not request `Permission.bluetoothConnect` at call start.
  - **ICE Restart Issues (`P2-22`):** `_remoteDescriptionSet` remains `true` during ICE restart (risking premature `addCandidate()`), and `_iceRestartAttempts` (max 2) never resets after reconnection.
  - **15s Hang on Early Failure (`P2-23`):** `_finish(..., sendSignal = true)` retries `_signaling.connect()` for up to 15s if `start()` failed before signaling connected.
  - **`CallForegroundService` (`P2-24`):** `android:stopWithTask="false"` without `onTaskRemoved()` leaves the foreground service/notification alive if swiped from Recents.
  - **Minor (`P3-04`–`P3-06`):** Asynchronous mutation of disposed `RTCVideoRenderer` in `_releaseMedia()`, missing `call_busy` handling / incoming dialog overlay risk over `CallScreen`, and no GSM/carrier call audio-focus interruption handling.
- **Real-Device Status:** **NOT VERIFIED.** End-to-end audio/video, NAT traversal via Metered TURN, network switching (Wi-Fi ↔ 4G/5G), backgrounding, and Bluetooth routing require physical two-device testing.

---

## 9. Firebase and Notification Audit

- **Verified Controls:** `send-incoming-call-notification` enforces caller identity, uses `vyom_claim_call_push_notification_v1` (90s lease, max 3 attempts) for `notify`, and prunes `UNREGISTERED` (404) tokens. `delete-account` cleans up `call_push_tokens`.
- **Confirmed Issues:**
  - **Multi-Account Token Collision & Stale Logout Token (`P1-17`):** `vyom_register_call_push_token_v1` rejects re-binding a token owned by another `user_id`, while `CallPushNotificationService.unregisterCurrentToken()` only unregisters if `_registeredToken` is cached in memory and `AuthService.signOut()` swallows offline errors. Offline logout leaves User A's token active and blocks User B from registering on that device.
  - **Notification Tap Stack Wipe & Cold-Start Race (`P1-18`):** `_handleCallTap()` (`call_push_notification_service.dart:218-231`) runs `pushNamedAndRemoveUntil(RouteNames.mainShell, (_) => false)` (destroying active chat/call stacks), queues `_pendingCallId` before checking `currentUser == null`, and races with `MainShell._handleIncomingCallRows()` lifecycle checks.
  - **Missed/Failed Call Dismissal (`P2-25`):** `dismiss` push is only sent on `cancelled`, leaving `missed`/`failed` notifications until Android's 45s `timeoutAfter`.

---

## 10. Android Release Audit

- **Verified Configuration:**
  - `applicationId` & `namespace`: `com.connect.vyom` (`android/app/build.gradle.kts:44,56`).
  - `versionCode` / `versionName`: `3` / `1.0.2` (from `pubspec.yaml:19`).
  - `compileSdk`, `minSdk`, `targetSdk`: inherited from `flutter.*` (`build.gradle.kts:45,59,60`).
  - Signing: `android/key.properties` and `android/app/upload-keystore.jks` are present; release signing is configured (`build.gradle.kts:69-84`).
  - Permissions: `CAMERA`, `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`, `FOREGROUND_SERVICE_CAMERA`, `BLUETOOTH_CONNECT`. `CallForegroundService` has `android:exported="false"`.
  - Release APK build succeeded (`build/app/outputs/flutter-apk/app-release.apk`, `102.1 MB`).
- **Confirmed Issues:**
  - **No R8/ProGuard Minification (`P1-04`):** `buildTypes.release` omits `isMinifyEnabled = true` and `isShrinkResources = true`.
  - **`allowBackup` Defaults to `true` (`P2-07`):** `AndroidManifest.xml:24-27` omits `android:allowBackup="false"`.
  - **Custom-Scheme Deep Links (`P2-12`):** Uses custom schemes (`com.connect.vyom://login-callback`, plus legacy `io.supabase.vyom://login-callback`) instead of Verified Android App Links (`https://` + `android:autoVerify="true"`).
  - **Implicit Cleartext & Tooling Warnings (`P3-03`):** `android:usesCleartextTraffic="false"` is not explicitly set; Gradle `8.14.0`, AGP `8.11.1`, and Kotlin `2.2.20` trigger Flutter deprecation warnings for upcoming SDK releases.

---

## 11. Performance and Scalability Audit

*Note: All scaling projections below are architectural estimates from static inspection, not load-test benchmarks.*

| Bottleneck | Source Reference | 1K Users | 10K Users | 100K Users | 1M Users |
|---|---|---|---|---|---|
| Unbounded `discoverable_profiles_v2` fetch | `database_service.dart:145-148` | Noticeable payload | Severe latency & memory spike | Client OOM / timeout | Complete failure |
| Unfiltered `messages` Realtime listeners | `main_shell.dart:355-363`, `database_service.dart:1581-1595` | Manageable | High unnecessary event churn | Connection/CPU saturation | Severe Realtime bottleneck |
| `vyom_can_message_user_v1` advisory locks in `SELECT` RLS | `20261205161600:178-201` | Low contention | Lock contention under concurrent chat reads | Severe DB lock queuing / deadlocks | DB outage under read load |
| 60s polling + Realtime on `ChatsScreen` | `chats_screen.dart:47-57` | Minor overhead | Wasted DB/API QPS | High PostgREST QPS | Unsustainable read amplification |
| `IndexedStack` keeping 6 tabs + `VibeScreen` resume refetch | `main_shell.dart:418`, `vibe_screen.dart:231` | Higher RAM usage | Battery & redundant query drain | High egress & backend QPS | Major cost & latency impact |
| `ListView(shrinkWrap: true)` in `ChatsScreen` | `chats_screen.dart:368-370` | Smooth | Jank with 50+ threads | Frame drops | UI freeze on heavy inboxes |

---

## 12. Privacy and Compliance Audit

- **Privacy Controls:** `PrivacyCenterScreen` persists `is_private`, `is_incognito`, `approximateDistance`, and `onlineStatus` to Supabase with optimistic rollback. Read Receipts and 2FA are UI placeholders (`P3-07`).
- **Account Deletion:** Both `PrivacyCenterScreen` and `SettingsScreen` invoke `delete-account` Edge Function, which cleans Storage, `call_push_tokens`, and `auth.users`. However, `SharedPreferences` local caches are not cleared (`P2-08`), `vyom_private_profile_media_objects` lacks `ON DELETE CASCADE` (`P3-01`), legacy `chat/chat_<uid>_*` objects are not cleaned (`P2-06`), and `delete-account` lacks recent-auth verification (`P2-16`).
- **Data Export (`P2-11`):** `privacy_center_screen.dart:489-505` writes unencrypted JSON personal data to `/storage/emulated/0/Download`.
- **Consent & Policies (`P1-13`, `P2-10`, `P2-18`):** `step01_account_setup_screen.dart` has dead Terms/Privacy link callbacks; `AiConsentManager.hasConsent()` reads only local `SharedPreferences` without hydrating from Supabase on login.
- **Moderation & Spam (`P2-26`):** `blockUser`, `muteUser`, and `submitUserReport` are implemented, but client-side rate limiting is missing on messaging, swipes, comments, and reports.
- **Production Logging (`P3-08`):** 289 `print`/`debugPrint` calls exist in `lib/` without `kDebugMode` guards.

---

## 13. Automated Test Results

| Check | Exact Command | Executed | Result | Relevant Output / Notes |
|---|---|---|---|---|
| **Dart Static Analysis (`lib`)** | `dart analyze lib` | Yes | **PASS** | `Analyzing lib... No issues found!` |
| **Dart Static Analysis (`test`)** | `dart analyze test` | Yes | **PASS** | `Analyzing test... No issues found!` |
| **Dart Formatting** | `dart format --output=none --set-exit-if-changed lib test` | Yes | **PASS** | `Formatted 224 files (0 changed) in 13.40 seconds.` |
| **Flutter Unit & Widget Tests** | `flutter test --no-pub` | Yes | **PASS** | `94` tests passed (`All tests passed!`) |
| **Android Release APK Build** | `flutter build apk --release` | Yes | **PASS** | Built `build\app\outputs\flutter-apk\app-release.apk` (`102.1MB`), exit code `0` |
| **APK Signature Verification** | `keytool -printcert -jarfile "build\app\outputs\flutter-apk\app-release.apk"` | Attempted | **NOT VERIFIED** | `keytool` not on system `PATH` |
| **pgTAP Database Tests** | `supabase test db` (`supabase/tests/chat_authorization.test.sql`) | No | **NOT VERIFIED** | Docker not used; no local Supabase DB running |
| **Edge Function Typecheck/Tests** | `deno check` / `deno test` | No | **NOT VERIFIED** | Deno runtime not executed in this read-only audit |

---

## 14. P0 / P1 / P2 / P3 Findings

### P0 — Critical

#### `P0-01`: Self-Approval & Arbitrary Row Mutation on `public.community_join_requests`
- **Severity:** P0 (Critical)
- **Affected Feature:** Community Circles / Join Requests
- **File Path:** `supabase/migrations/202612020004_community_circles_geo_admin.sql`
- **Line Reference:** Lines 37, 77–92 (`community_join_requests_update`)
- **Technical Explanation:** The `UPDATE` RLS policy uses `USING (user_id = (SELECT auth.uid()) OR EXISTS (...))` without a `WITH CHECK` clause.
- **Root Cause:** Omission of `WITH CHECK` restricting applicants to only cancelling (`status = 'cancelled'`) or preventing `status = 'accepted'` / `community_id` / `request_type` mutation.
- **Realistic Impact:** Any authenticated user who creates a join request (`user_id = auth.uid()`) can update their own row via PostgREST to `status = 'accepted'`, bypassing circle admin approval and geo/country checks.
- **Verification Method:** Static SQL inspection of `202612020004_community_circles_geo_admin.sql:77-92`.
- **Recommended Fix:** Split `UPDATE` policies or add a `WITH CHECK` clause restricting applicants to `status = 'cancelled'` while preserving `community_id`, `user_id`, and `request_type`, and allowing `status = 'accepted'` only for circle admins/owners.
- **Required Tests:** pgTAP test verifying applicant `UPDATE` to `status = 'accepted'` fails with RLS violation.
- **Status:** **Confirmed**

#### `P0-02`: Unbounded Full-Table Fetch in `fetchDiscoverProfiles()`
- **Severity:** P0 (Critical)
- **Affected Feature:** Discover, Vibe, Vyom AI, Connections, Safety
- **File Path:** `lib/core/services/database_service.dart`
- **Line Reference:** Lines 145–148
- **Technical Explanation:** `client.from('discoverable_profiles_v2').select().order('created_at', ascending: false)` executes with no `.limit()` or `.range()`.
- **Root Cause:** Missing pagination/limit parameters in the shared profile fetch method.
- **Realistic Impact:** Downloads the entire `discoverable_profiles_v2` table on every Discover/Vibe/match screen load, causing severe DB/egress load and client OOM/timeouts at scale.
- **Verification Method:** Static code inspection of `database_service.dart:145-148`.
- **Recommended Fix:** Add mandatory `.range(offset, offset + limit - 1)` pagination (e.g., `limit = 20`) and cursor/offset support across callers.
- **Required Tests:** Unit/integration test verifying `fetchDiscoverProfiles` enforces a bounded page size.
- **Status:** **Confirmed**

#### `P0-03`: Monetization & Paywall Stubbed ("Coming Soon") Without Billing SDK
- **Severity:** P0 (Critical — Release Blocker for Paid Tiers)
- **Affected Feature:** Subscriptions / VIP Paywall
- **File Path:** `lib/features/subscriptions/screens/paywall_screen.dart`, `lib/features/subscriptions/screens/subscription_tiers_screen.dart`, `pubspec.yaml`
- **Line Reference:** `paywall_screen.dart:83-118`; `subscription_tiers_screen.dart:35,47,86,191-202`
- **Technical Explanation:** No billing SDK (`in_app_purchase` / `purchases_flutter`) is present; upgrade buttons show `"Coming Soon"` dialogs/snackbars.
- **Root Cause:** Billing integration and server-side receipt verification are not implemented.
- **Realistic Impact:** Users cannot purchase subscriptions; shipping paywall pricing UI without functional Play Billing risks Play Store policy rejection.
- **Verification Method:** Static inspection + `flutter test` (`subscription_tiers_screen_test.dart`).
- **Recommended Fix:** Integrate Google Play Billing with server-side purchase verification and entitlement sync, or remove paid subscription entry points prior to release.
- **Required Tests:** Play Billing sandbox purchase, restore, and server-side entitlement verification tests.
- **Status:** **Confirmed**

---

### P1 — High

#### `P1-01`: Unauthenticated Auth Bypass ("Explore App Demo Directly") & Missing Route Guards
- **Severity:** P1 (High)
- **Affected Feature:** Authentication & Navigation
- **File Path:** `lib/features/auth/screens/welcome_screen.dart`, `lib/core/routes/app_routes.dart`
- **Line Reference:** `welcome_screen.dart:294-307`; `app_routes.dart:79-441`
- **Technical Explanation:** `WelcomeScreen` exposes `'Explore App Demo Directly →'` in release builds without `kDebugMode`, navigating straight to `RouteNames.mainShell`. `onGenerateRoute` performs no session check.
- **Root Cause:** Demo shortcut left enabled in production UI and no route-level auth middleware.
- **Realistic Impact:** Unauthenticated users can enter the authenticated shell, trigger failing/unauthorized queries, and bypass onboarding/auth flows.
- **Verification Method:** Static inspection of `welcome_screen.dart` and `app_routes.dart`.
- **Recommended Fix:** Gate or remove the demo button (`if (kDebugMode)`) and enforce an auth guard in `AppRoutes.onGenerateRoute` for protected routes.
- **Required Tests:** Widget test verifying protected routes redirect to `WelcomeScreen` when unauthenticated.
- **Status:** **Confirmed**

#### `P1-02`: Session Tokens Stored in Plaintext `SharedPreferences`
- **Severity:** P1 (High)
- **Affected Feature:** Authentication / Session Persistence
- **File Path:** `lib/core/services/auth_service.dart`, `pubspec.yaml`, `lib/features/codex/screens/codex_screen.dart`
- **Line Reference:** `auth_service.dart:51-61`; `pubspec.yaml:52`; `codex_screen.dart:220`
- **Technical Explanation:** `flutter_secure_storage` is in `pubspec.yaml` but never imported. `Supabase.initialize` uses default `SharedPreferences` local storage.
- **Root Cause:** Custom `LocalStorage` adapter backed by `FlutterSecureStorage` was never implemented.
- **Realistic Impact:** Supabase access and refresh tokens are stored unencrypted in XML on disk (and exposed to ADB/cloud backups when `allowBackup` is enabled).
- **Verification Method:** Workspace-wide search for `flutter_secure_storage` in `lib/`.
- **Recommended Fix:** Implement a `LocalStorage` subclass backed by `FlutterSecureStorage` and pass it to `FlutterAuthClientOptions(localStorage: ...)`.
- **Required Tests:** Unit test verifying token persistence/retrieval via secure storage adapter.
- **Status:** **Confirmed**

#### `P1-03`: Incomplete Password Reset Flow
- **Severity:** P1 (High)
- **Affected Feature:** Password Recovery
- **File Path:** `lib/core/services/auth_service.dart`, `lib/core/services/call_push_notification_service.dart`
- **Line Reference:** `auth_service.dart:139-144`; `call_push_notification_service.dart:154`
- **Technical Explanation:** `sendPasswordReset` sends a deep-link email, but no listener handles `AuthChangeEvent.passwordRecovery` and no UI calls `updateUser(UserAttributes(password: ...))`.
- **Root Cause:** Deep link recovery handler and "Set New Password" screen were never wired.
- **Realistic Impact:** Users who request a password reset cannot complete setting a new password in the app.
- **Verification Method:** Search across `lib/` for `passwordRecovery` and `updateUser`.
- **Recommended Fix:** Listen for `AuthChangeEvent.passwordRecovery` in `AuthService` / `VyomApp` and route to a dedicated password-update screen calling `updateUser`.
- **Required Tests:** Auth state change test for `AuthChangeEvent.passwordRecovery`.
- **Status:** **Confirmed**

#### `P1-04`: Android Release Build Disables R8/ProGuard Minification & Obfuscation
- **Severity:** P1 (High)
- **Affected Feature:** Android Release Packaging
- **File Path:** `android/app/build.gradle.kts`
- **Line Reference:** Lines 78–84
- **Technical Explanation:** `buildTypes.release` does not set `isMinifyEnabled = true`, `isShrinkResources = true`, or `proguardFiles(...)`.
- **Root Cause:** Default release buildType left unconfigured for R8.
- **Realistic Impact:** Larger APK (`102.1 MB`) and unminified/unobfuscated Kotlin/Java bytecode, easing reverse engineering.
- **Verification Method:** Inspection of `android/app/build.gradle.kts:78-84`.
- **Recommended Fix:** Enable `isMinifyEnabled = true` and `isShrinkResources = true` with `proguard-rules.pro` covering WebRTC, Firebase, and Gson/reflection rules, and test the resulting APK.
- **Required Tests:** Release APK smoke test (startup, auth, WebRTC call, FCM push) with R8 enabled.
- **Status:** **Confirmed**

#### `P1-05`: `community_join_requests` `INSERT` Policy Allows Forging `status = 'accepted'`
- **Severity:** P1 (High)
- **Affected Feature:** Community Circles
- **File Path:** `supabase/migrations/202612020004_community_circles_geo_admin.sql`
- **Line Reference:** Lines 57–75 (`community_join_requests_insert`)
- **Technical Explanation:** `WITH CHECK` on `INSERT` does not require `status = 'pending'`.
- **Root Cause:** Missing status constraint in `INSERT` policy.
- **Realistic Impact:** An applicant can insert a join request row already marked `'accepted'`.
- **Verification Method:** Static SQL inspection.
- **Recommended Fix:** Add `AND status = 'pending'` for `request_type = 'application'` in `community_join_requests_insert`.
- **Required Tests:** pgTAP test verifying `INSERT` with `status = 'accepted'` fails.
- **Status:** **Confirmed**

#### `P1-06`: `public.user_follows` Direct DML Bypasses Block & Private-Profile Controls
- **Severity:** P1 (High)
- **Affected Feature:** Social Graph / Follow System
- **File Path:** `supabase/migrations/202612010002_user_follows.sql`
- **Line Reference:** Lines 11, 21–50
- **Technical Explanation:** `authenticated` has direct `INSERT`/`UPDATE`/`DELETE` grants; `user_follows_insert_own` only checks `follower_id = auth.uid() AND target_id <> auth.uid()::text`, and `user_follows_update_own` allows mutating `target_id`.
- **Root Cause:** Missing block/privacy checks and unrestricted `UPDATE` policy.
- **Realistic Impact:** Users can follow someone who blocked them or follow private accounts without approval.
- **Verification Method:** Static SQL inspection.
- **Recommended Fix:** Revoke `UPDATE` on `user_follows`, enforce block/private-profile checks in `INSERT` RLS or route mutations through `SECURITY DEFINER` RPCs.
- **Required Tests:** pgTAP test verifying blocked/private follow attempts fail.
- **Status:** **Confirmed**

#### `P1-07`: `nearby_profiles_v1`, `nearby_community_posts_v1`, `nearby_vyom_reels_v1` Bypass Block & Privacy Filters
- **Severity:** P1 (High)
- **Affected Feature:** Nearby Discovery / Geo Search
- **File Path:** `supabase/migrations/202605120001_nearby_discovery.sql`, `supabase/migrations/202612030006_nearby_profiles_include_official_premium.sql`
- **Line Reference:** `202605120001:21-191`; `202612030006:2-61`
- **Technical Explanation:** These `SECURITY DEFINER` RPCs do not filter out `explore_user_controls` (`control = 'block'`); `nearby_profiles_v1` also omits `is_current_member_active()`, `age >= 18`, and `profile_visibility.discoverability`.
- **Root Cause:** `SECURITY DEFINER` bypasses RLS and the RPC queries omitted block/privacy predicates.
- **Realistic Impact:** Blocked users can still see the blocker's profile, posts, reels, and approximate `distance_km`.
- **Verification Method:** Static SQL inspection.
- **Recommended Fix:** Add bidirectional block checks (`NOT EXISTS` in `explore_user_controls`), `is_current_member_active()`, `age >= 18`, and `discoverability` checks to all three RPCs.
- **Required Tests:** pgTAP test verifying blocked pairs are excluded from all three RPCs.
- **Status:** **Confirmed**

#### `P1-08`: Advisory Locks Inside `vyom_can_message_user_v1` Called on Every RLS `SELECT` Scan
- **Severity:** P1 (High)
- **Affected Feature:** Chat, Realtime, Storage RLS Performance & Concurrency
- **File Path:** `supabase/migrations/20261205161600_p0_chat_block_authorization.sql`, `202612060002`, `20261205193000`
- **Line Reference:** `20261205161600:178-201`; `202612060002:14,19,38,43`; `20261205193000:40`
- **Technical Explanation:** `vyom_can_message_user_v1` acquires 3 `pg_advisory_xact_lock` locks per call and is evaluated inside `SELECT` RLS policies and `STABLE` function `get_chat_partner_profiles_v1`.
- **Root Cause:** Write-path serialization locks placed inside a general authorization helper used by `SELECT` policies.
- **Realistic Impact:** Lock contention and deadlock risk under concurrent chat/inbox reads.
- **Verification Method:** Static SQL inspection.
- **Recommended Fix:** Separate read-only `vyom_can_message_user_v1` (no locks) from write-path `vyom_lock_user_pair_v1` (called only in `SECURITY DEFINER` mutation RPCs).
- **Required Tests:** Concurrency load test on chat `SELECT` queries while mutating blocks/messages.
- **Status:** **Confirmed**

#### `P1-09`: Owners Cannot Delete Legacy Private Profile Photos in `photos` Bucket
- **Severity:** P1 (High)
- **Affected Feature:** Profile Media Management
- **File Path:** `supabase/migrations/202612060001_profile_media_storage_security.sql`
- **Line Reference:** Lines 825–837 (`vyom_photos_media_delete_guard_v1`)
- **Technical Explanation:** Restrictive `DELETE` policy requires `NOT public.vyom_private_profile_photo_object_v1(name)`.
- **Root Cause:** Guard intended to protect private photos from others also blocks the owning user's Storage `DELETE`.
- **Realistic Impact:** Users cannot remove their own legacy private profile photos via the client.
- **Verification Method:** Static SQL inspection.
- **Recommended Fix:** Allow object owners (`(storage.foldername(name))[2] = auth.uid()::text` or `owner = auth.uid()`) to delete their own private profile photos.
- **Required Tests:** Storage RLS test verifying owner `DELETE` succeeds and non-owner `DELETE` fails.
- **Status:** **Confirmed**

#### `P1-10`: Duplicate Supabase Migration Version Prefix `202612030001`
- **Severity:** P1 (High)
- **Affected Feature:** Database Migration Pipeline
- **File Path:** `supabase/migrations/202612030001_chat_partner_profiles_rpc.sql`, `supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql`
- **Line Reference:** Filename version prefixes
- **Technical Explanation:** Two migration files share timestamp `202612030001`.
- **Root Cause:** Concurrent/manual migration creation with identical timestamp.
- **Realistic Impact:** `supabase db push` / `migration up` fails or skips one migration due to primary key collision in `supabase_migrations.schema_migrations`.
- **Verification Method:** Directory listing of `supabase/migrations/`.
- **Recommended Fix:** Reconcile `supabase_migrations.schema_migrations` on remote environments first, then assign a unique timestamp to the unapplied/later migration.
- **Required Tests:** Clean `supabase db reset` / staging migration run.
- **Status:** **Confirmed**

#### `P1-11` & `P1-12`: Lack of State Management & Monolithic `DatabaseService` (4,880 Lines)
- **Severity:** P1 (High — Maintainability & Reliability)
- **Affected Feature:** Application Architecture
- **File Path:** `pubspec.yaml`, `lib/core/services/database_service.dart`
- **Line Reference:** `database_service.dart:1-4880`
- **Technical Explanation:** No Riverpod/Bloc/Provider; raw `setState()` across screens and a 4,880-line singleton `DatabaseService` mixing network, cache, and mapping logic.
- **Root Cause:** Organic feature growth without domain repositories or state containers.
- **Realistic Impact:** Tight coupling, duplicated fetch logic, and difficult regression testing.
- **Verification Method:** Static inspection of `pubspec.yaml` and `database_service.dart`.
- **Recommended Fix:** Incrementally extract feature repositories and adopt a structured state-management solution.
- **Required Tests:** Repository unit tests with mocked Supabase clients.
- **Status:** **Confirmed**

#### `P1-13`: Dead Terms of Service & Privacy Policy Links in Onboarding
- **Severity:** P1 (High — Compliance)
- **Affected Feature:** Onboarding / Legal Consent
- **File Path:** `lib/features/onboarding/screens/step01_account_setup_screen.dart`
- **Line Reference:** Lines 388–402
- **Technical Explanation:** Both links have `onLinkTap: () {}` no-op callbacks.
- **Root Cause:** Navigation to `CodexScreen` was never wired.
- **Realistic Impact:** Users cannot read Terms or Privacy Policy during account setup.
- **Verification Method:** Static code inspection.
- **Recommended Fix:** Wire `onLinkTap` to navigate to `CodexScreen` (Privacy Policy / Terms sections).
- **Required Tests:** Widget test tapping both links and verifying navigation.
- **Status:** **Confirmed**

#### `P1-14`: Memory Leak in `VibeScreen._openCommentsSheet()`
- **Severity:** P1 (High)
- **Affected Feature:** Vibe Reels Comments
- **File Path:** `lib/features/vibe/screens/vibe_screen.dart`
- **Line Reference:** Lines 943–944
- **Technical Explanation:** `final TextEditingController commentCtrl = TextEditingController();` is created inside `_openCommentsSheet()` and never disposed when the bottom sheet closes.
- **Root Cause:** Missing `.whenComplete(commentCtrl.dispose)` or stateful sheet widget.
- **Realistic Impact:** Leaks a `TextEditingController` and its listeners every time a user opens comments.
- **Verification Method:** Static code inspection.
- **Recommended Fix:** Move the comment sheet into a `StatefulWidget` that disposes `commentCtrl` in `dispose()`, or dispose it when the `showModalBottomSheet` future completes.
- **Required Tests:** Widget test opening/closing comment sheet without leaks.
- **Status:** **Confirmed**

#### `P1-15`: Silently Swallowed Exceptions & Missing Error States Across Core Screens
- **Severity:** P1 (High)
- **Affected Feature:** Profile, Vibe, Community, Vyom AI, Connections, MainShell
- **File Path:** `profile_screen.dart:176`, `vibe_screen.dart:650-655`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364`
- **Line Reference:** Cited lines above
- **Technical Explanation:** `catch (_) {}` or `catch (e) { debugPrint(...); }` clears loading spinners without showing an error message or retry action.
- **Root Cause:** Missing error state fields and user-facing error banners/snackbars.
- **Realistic Impact:** Offline or failing requests appear as empty states (`"No Vibes yet"`) or silently fail (e.g., failed avatar upload).
- **Verification Method:** Static code inspection.
- **Recommended Fix:** Surface explicit error states with retry buttons and user-visible feedback on mutations.
- **Required Tests:** Widget tests simulating network exceptions and asserting error/retry UI.
- **Status:** **Confirmed**

#### `P1-16`: Duplicate / Simultaneous Call Race Condition (Dropped Advisory Locks)
- **Severity:** P1 (High)
- **Affected Feature:** WebRTC Calling
- **File Path:** `supabase/migrations/20261205161600_p0_chat_block_authorization.sql`, `lib/features/chat/screens/individual_chat_screen.dart`
- **Line Reference:** `20261205161600:739-831` (vs `202612050003:35-40`); `individual_chat_screen.dart:219-283`
- **Technical Explanation:** `20261205161600` rewrote `vyom_start_call_v1` without `pg_advisory_xact_lock`, and `_startCall()` has no client debounce.
- **Root Cause:** Regression when adding `vyom_can_message_user_v1` to `vyom_start_call_v1`.
- **Realistic Impact:** Simultaneous calls or double-taps can both pass the `EXISTS` check under `READ COMMITTED` and create duplicate active calls.
- **Verification Method:** Diff/inspection of `202612050003` vs `20261205161600` and `individual_chat_screen.dart`.
- **Recommended Fix:** Restore `vyom_lock_user_pair_v1(v_caller_id, p_receiver_id)` inside `vyom_start_call_v1` and add an in-flight guard in `_startCall()`.
- **Required Tests:** Concurrent `vyom_start_call_v1` test verifying only one call succeeds.
- **Status:** **Confirmed**

#### `P1-17`: FCM Token Collision / Stale Token After Logout Blocks Subsequent Users on Same Device
- **Severity:** P1 (High)
- **Affected Feature:** Push Notifications / Multi-Account
- **File Path:** `supabase/migrations/202612050003_call_enforcement_and_push.sql`, `lib/core/services/call_push_notification_service.dart`, `lib/core/services/auth_service.dart`
- **Line Reference:** `202612050003:224-235`; `call_push_notification_service.dart:250-264`; `auth_service.dart:116-123`
- **Technical Explanation:** `vyom_register_call_push_token_v1` throws if the FCM token is already bound to another `user_id`, while `unregisterCurrentToken()` only runs if `_registeredToken` is in memory and `signOut()` ignores offline unregister failures.
- **Root Cause:** Strict token-ownership error on `ON CONFLICT (token)` without device-reassignment or `FirebaseMessaging.deleteToken()` on logout.
- **Realistic Impact:** User A continues receiving call pushes after offline logout, and User B on the same device is permanently blocked from registering for call notifications.
- **Verification Method:** Static inspection of SQL RPC and Dart services.
- **Recommended Fix:** Call `FirebaseMessaging.instance.deleteToken()` on `signOut()`, unregister by token even if `_registeredUserId` isn't cached, and allow `vyom_register_call_push_token_v1` to reassign the current device's FCM token to the authenticated caller.
- **Required Tests:** Multi-account login/logout push registration test.
- **Status:** **Confirmed**

#### `P1-18`: Notification Tap Navigation Wipes Active Stack & Cold-Start Lifecycle Race
- **Severity:** P1 (High)
- **Affected Feature:** Incoming Call Push Navigation
- **File Path:** `lib/core/services/call_push_notification_service.dart`, `lib/main.dart`, `lib/features/main_shell.dart`
- **Line Reference:** `call_push_notification_service.dart:218-231`; `main.dart:34`; `main_shell.dart:69-71,185`
- **Technical Explanation:** `_handleCallTap()` executes `pushNamedAndRemoveUntil(RouteNames.mainShell, (_) => false)`, queues `_pendingCallId` before checking `currentUser == null`, and races with `MainShell`'s `AppLifecycleState.resumed` check on cold start.
- **Root Cause:** Unconditional stack reset and pre-mount initialization order.
- **Realistic Impact:** Tapping a call notification destroys active chat/call screens, and cold-start notification taps can miss showing the incoming call dialog.
- **Verification Method:** Static inspection of `call_push_notification_service.dart` and `main_shell.dart`.
- **Recommended Fix:** Check `currentUser != null` before queueing `_pendingCallId`, avoid resetting the entire stack if `MainShell` is already mounted, and handle pending call presentation once `MainShell` is active.
- **Required Tests:** Cold-start and warm-start notification tap integration tests.
- **Status:** **Confirmed**

#### `P1-19`: Unfiltered Realtime `messages` Subscriptions & Redundant Network Requests
- **Severity:** P1 (High — Scalability)
- **Affected Feature:** Chats & Vibe Feed
- **File Path:** `lib/features/main_shell.dart`, `lib/core/services/database_service.dart`, `lib/features/vibe/screens/vibe_screen.dart`, `lib/features/chat/screens/chats_screen.dart`
- **Line Reference:** `main_shell.dart:355-363`; `database_service.dart:1581-1595`; `vibe_screen.dart:231-234,419-433`; `chats_screen.dart:47-57`
- **Technical Explanation:** Realtime subscriptions on `messages` have no row filter; `ChatsScreen` polls every 60s alongside Realtime; `VibeScreen` re-runs 5 queries on every `AppLifecycleState.resumed`.
- **Root Cause:** Missing Realtime filters and lifecycle debouncing.
- **Realistic Impact:** Excessive backend QPS, battery drain, and client event churn.
- **Verification Method:** Static code inspection.
- **Recommended Fix:** Scope Realtime subscriptions, remove redundant 60s polling when Realtime is connected, and debounce resume refreshes.
- **Required Tests:** Profiling network call counts on lifecycle resume and chat updates.
- **Status:** **Confirmed**

---

### P2 — Medium

| ID | Feature | File & Line Reference | Summary & Recommended Fix | Status |
|---|---|---|---|---|
| **P2-01** | Discovery View | `202612030003:20-80`, `202612030004:8-69` | `discoverable_profiles_v2` lacks `security_invoker = true` and block filtering. Add `security_invoker = true` and block checks. | Confirmed |
| **P2-02** | Chat Deletion / Auto-Delete | `202612020005:42-152` | `delete_conversation_messages_v1`, `set_conversation_auto_delete_v1`, `purge_expired_messages_v1` lack `vyom_can_message_user_v1` check, letting blocked users wipe partner chat history. | Confirmed |
| **P2-03** | Call History RLS | `202612050001:31-34` | `calls_read_participant` remains readable after blocking; add `vyom_can_message_user_v1` check or hide blocked history. | Confirmed |
| **P2-04** | Storage (`photos` Bucket) | `202612060001:561-567` | `vyom_photos_public_read_v1` exposes `community_posts.is_private` and `vyom_reels.is_private` media to `anon` and all users. Move private post/reel media to private paths/bucket. | Confirmed |
| **P2-05** | Storage (`verification-docs`) | `202611280003:93-95`, `20261205195000:2-15` | `verification-docs` bucket has no `file_size_limit`. Set an explicit size cap (e.g., 10 MB). | Confirmed |
| **P2-06** | Legacy Chat Storage Paths | `202612060001:288-344,391-393`, `account_deletion.ts:124-134` | Legacy `chat/chat_<uid>_*` paths trigger `strpos(m.content, ...)` scans on `messages` and are missed by `delete-account` cleanup. Migrate legacy paths and update cleanup. | Confirmed |
| **P2-07** | Android Backup | `AndroidManifest.xml:24-27` | `android:allowBackup` defaults to `true`, exposing `SharedPreferences` to ADB/cloud backups. Set `android:allowBackup="false"`. | Confirmed |
| **P2-08** | Logout / Delete Local Cache | `auth_service.dart:116-136`, `database_service.dart:2561-2587` | App-level `SharedPreferences` keys (`vyom_ai_consent_*`, `local_profile_repository`, etc.) are not cleared on sign-out or account deletion. Clear user-scoped local prefs. | Confirmed |
| **P2-09** | Auth Error & Enumeration | `email_auth_bottom_sheet.dart:67-72,111-120,153-160` | Raw `AuthException.message` shown; password reset differentiates success vs error. Normalize auth/reset messages. | Confirmed |
| **P2-10** | AI Consent Sync | `ai_consent_manager.dart:14-31` | `hasConsent` reads only local `SharedPreferences` and does not hydrate from Supabase on new devices. Hydrate consents from Supabase on login. | Confirmed |
| **P2-11** | GDPR Data Export | `privacy_center_screen.dart:489-505` | Writes unencrypted JSON personal data to world-readable `/storage/emulated/0/Download`. Use scoped share sheet or warn/encrypt. | Confirmed |
| **P2-12** | Android Deep Links | `AndroidManifest.xml:52-64` | Custom schemes (`com.connect.vyom://`, legacy `io.supabase.vyom://`) lack Verified App Links (`https://` + `android:autoVerify="true"`). | Suspected |
| **P2-13** | Community Geo Spoofing | `202612020004:322-373` | `apply_to_community_v1` trusts client-supplied `p_user_lat`, `p_user_lon`, `p_user_country`. Validate against server-side profile/verified location. | Confirmed |
| **P2-14** | Edge Function (`ai-wingman`) | `supabase/functions/ai-wingman/index.ts:86-125` | `body.context` interpolated into `systemContext` (prompt injection), no rate limit, and `GEMINI_API_KEY` passed in URL `?key=` instead of `x-goog-api-key` header. | Confirmed |
| **P2-15** | Edge Function (`send-incoming-call-notification`) | `supabase/functions/send-incoming-call-notification/index.ts:243-265` | `action: 'dismiss'` lacks dispatch lease/rate limit. | Confirmed |
| **P2-16** | Edge Functions (`delete-account`, `call-turn-credentials`) | `delete-account/index.ts`, `call-turn-credentials/index.ts` | No per-user rate limits; `delete-account` lacks recent-auth check; CORS is `*`. | Confirmed |
| **P2-17** | Subscriptions Dark Mode UI | `subscription_tiers_screen.dart:104,155` | Hardcoded `Colors.white` cards and `Colors.white24` `Divider` break dark mode / visibility. | Confirmed |
| **P2-18** | Onboarding Legal & Flows | `step15_consent_screen.dart:186-222`, `app_routes.dart:92,426` | `step15` shows 2-sentence dialog instead of full policy; duplicate `OnboardingFlowScreen` and `CreateProfileWizardScreen` routes exist. | Confirmed |
| **P2-19** | Local-Only Travel Mode | `travel_mode_screen.dart:67-118` | Travel Mode persists only to `SharedPreferences`, not Supabase. | Confirmed |
| **P2-20** | WebRTC Timer Leaks | `webrtc_call_controller.dart:908-922` | `dispose()` omits `_iceRestartTimer?.cancel()` and `_statsTimer?.cancel()`. | Confirmed |
| **P2-21** | WebRTC Bluetooth Audio | `webrtc_call_controller.dart:139-140,763-781` | Uses `setSpeakerphoneOn(false)` instead of `setSpeakerphoneOnButPreferBluetooth()` and delays `Permission.bluetoothConnect`. | Confirmed |
| **P2-22** | WebRTC ICE Restart | `webrtc_call_controller.dart:450-503,566-584,617-628` | `_remoteDescriptionSet` stays `true` during ICE restart; `_iceRestartAttempts` never resets after reconnect. | Confirmed |
| **P2-23** | WebRTC Early-Fail Hang | `webrtc_call_controller.dart:193-197,814-817` | Early `start()` failure triggers `_finish(..., sendSignal = true)`, blocking up to 15s reconnecting signaling. | Confirmed |
| **P2-24** | Android Call Foreground Service | `AndroidManifest.xml:66-70`, `CallForegroundService.kt:30-75` | `stopWithTask="false"` without `onTaskRemoved()` leaves service/notification stuck if swiped from Recents. | Confirmed |
| **P2-25** | Missed/Failed Call Push | `webrtc_call_controller.dart:838-849` | `dismiss` push only sent for `cancelled`, not `missed`/`failed`. | Confirmed |
| **P2-26** | List Virtualization, Caching & Rate Limits | `chats_screen.dart:368-370`, `vibe_screen.dart:1227-1258`, 8 files with `Image.network` | `shrinkWrap: true` disables chat list virtualization; Vibe lacks pagination; 9 raw `Image.network` calls bypass `VyomNetworkImage`; no client cooldown on messages/swipes/reports; `MainShell` `IndexedStack` keeps 6 tabs alive; no `connectivity_plus` offline banner. | Confirmed |

---

### P3 — Low

| ID | Feature | File & Line Reference | Summary | Status |
|---|---|---|---|---|
| **P3-01** | Storage Metadata Cleanup | `202612060001:8-14` | `vyom_private_profile_media_objects` has no `ON DELETE CASCADE` FK to `auth.users`/`profiles`. | Confirmed |
| **P3-02** | SQL Function Security | `202612020004:94-117`, `202611290002:7-27` | `vyom_haversine_km` lacks `SET search_path = ''`; `get_follow_stats_v1` lacks block check and is redefined 3 times. | Confirmed |
| **P3-03** | Android Manifest & Tooling | `AndroidManifest.xml:24`, `build.gradle.kts` | `android:usesCleartextTraffic="false"` not explicit (`http://` allowed in `vyom_network_image.dart` & `geoapify_place_service.dart`); Gradle/AGP/Kotlin upgrade warnings. | Confirmed |
| **P3-04** | WebRTC Renderer Disposal | `webrtc_call_controller.dart:893-894,917-920` | `_releaseMedia()` mutates `srcObject = null` asynchronously after `localRenderer`/`remoteRenderer` are disposed. | Confirmed |
| **P3-05** | WebRTC Busy / Carrier Call | `main_shell.dart:166-201`, `MainActivity.kt` | Unused `call_busy` state; incoming dialog can overlay `CallScreen`; no GSM/carrier audio-focus listener. | Confirmed |
| **P3-06** | FCM Response Stream | `send-incoming-call-notification/index.ts:434-436` | `response.body?.cancel()` not called on `response.ok` inside token loop. | Confirmed |
| **P3-07** | UI Placeholders & Dead Code | `step01_account_setup_screen.dart:95-103`, `privacy_center_screen.dart:297-361`, `mock_repository.dart:8`, `main.dart:80-83` | Simulated username check; Read Receipts & 2FA stubs; unused `MockRepository`; raw `_initializationError.toString()` shown on bootstrap failure. | Confirmed |
| **P3-08** | Production Logging | Workspace-wide (`lib/`) | 289 `print` / `debugPrint` calls without `kDebugMode` guards. | Confirmed |
| **P3-09** | Outdated `README.md` | `README.md` | References old `com.yourcompany.vyom` package and mock architecture. | Confirmed |

---

## 15. Unverified Items

1. **Remote Supabase Database State & Missing Base Tables:** Tables created outside `supabase/migrations/` (`profiles`, `conversations`, `messages`, `communities`, `vyom_reels`, etc.) and external helper functions (`is_current_member_active`, `is_community_member`, `admin_has_permission`) could not be verified without remote DB access.
2. **pgTAP & Edge Function Runtime Execution:** `supabase/tests/chat_authorization.test.sql` (87 assertions) and Deno Edge Function tests were not executed (no Docker/local Supabase stack).
3. **Physical-Device WebRTC & FCM Behavior:** Real-network calling, Metered TURN NAT traversal, Wi-Fi ↔ cellular handoff, Bluetooth headset routing, background/killed-state FCM wakeups, and Android APK installation/runtime behavior were not verified on physical hardware.
4. **Release APK Certificate Inspection:** `keytool` was not on `PATH` to inspect the embedded signing certificate of `app-release.apk`.
5. **External Provider Restrictions:** Google OAuth SHA-1/package restrictions, Geoapify key quotas, and Metered TURN rotation cron schedule require verification in their respective provider consoles.

---

## 16. Recommended Remediation Roadmap

### Phase 1 — Immediate Blockers (P0 & Security P1)
1. **Fix `community_join_requests` RLS (`P0-01`, `P1-05`):** Add `WITH CHECK` to `UPDATE` and `status = 'pending'` to `INSERT`.
2. **Paginate `fetchDiscoverProfiles` (`P0-02`):** Enforce `.range()` / `.limit()` across all discovery callers.
3. **Decide Monetization Scope (`P0-03`):** Integrate Google Play Billing + server verification or remove subscription purchase UI for initial launch.
4. **Lock Down Client Auth (`P1-01`, `P1-02`, `P1-03`):** Remove/guard `'Explore App Demo Directly →'`, add route guards, wire `FlutterSecureStorage` into `Supabase.initialize`, and implement `AuthChangeEvent.passwordRecovery` + password update UI.
5. **Fix Backend Block & Lock Issues (`P1-06`, `P1-07`, `P1-08`, `P1-09`, `P1-10`):** Add block/privacy checks to `user_follows` and `nearby_*` RPCs, remove advisory locks from `SELECT`-path `vyom_can_message_user_v1`, fix owner private-photo deletion, and reconcile duplicate migration `202612030001`.

### Phase 2 — Calling, Push & Android Release Hardening (Remaining P1 & High-Value P2)
6. **Fix Calling & FCM Lifecycle (`P1-16`, `P1-17`, `P1-18`, `P2-20`–`P2-25`):** Restore `pg_advisory_xact_lock` in `vyom_start_call_v1`, clear/reassign FCM tokens cleanly across accounts, fix notification tap stack/cold-start handling, cancel leaked timers, prefer Bluetooth, and handle `onTaskRemoved` in `CallForegroundService`.
7. **Harden Android Release (`P1-04`, `P2-07`, `P2-12`):** Enable R8/ProGuard (`isMinifyEnabled = true`, `isShrinkResources = true`), set `android:allowBackup="false"`, and configure Verified App Links.
8. **Fix Leaks, Error States & Legal Links (`P1-13`, `P1-14`, `P1-15`, `P1-19`):** Dispose `commentCtrl` in `VibeScreen`, surface error/retry UI, wire Terms/Privacy links, and filter Realtime `messages` listeners.

### Phase 3 — Verification & Release Gate
9. Run `supabase db reset` + pgTAP tests in staging, deploy Edge Functions with rate limits & `x-goog-api-key` header, and execute physical two-device WebRTC + FCM + R8 release APK QA.

---

## 17. Final Production Readiness Verdict

**Verdict:** **`NOT READY — Critical blockers exist.`**

Despite passing local Dart static analysis, formatting, 94 unit/widget tests, and producing a release APK, confirmed **P0** critical issues (including the `community_join_requests` RLS self-approval vulnerability, unbounded full-table discovery query, and unimplemented billing) and **P1** security/reliability defects (auth bypass, plaintext token storage, FCM multi-account collision, and dropped call advisory locks) must be resolved and verified on staging and physical devices before public release.

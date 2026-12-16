# VYOM — Verified Remediation Roadmap

**Date:** December 6, 2026  
**Source Audit:** [VYOM_COMPLETE_PRODUCTION_AUDIT.md](file:///c:/Users/Administrator/Desktop/Vyom/VYOM_COMPLETE_PRODUCTION_AUDIT.md)  
**Change Control:** **NO CODE, MIGRATIONS, OR CONFIGURATIONS MODIFIED.** This document is a verified, evidence-based remediation plan awaiting explicit approval before Phase 2 implementation.

---

## 1. Independent Verification Summary

Every **P0 (3)** and **P1 (19)** finding from `VYOM_COMPLETE_PRODUCTION_AUDIT.md` was independently re-verified against the actual source files, PostgreSQL `USING`/`WITH CHECK` semantics, and existing migrations.

- **Confirmed P0 Findings:** **3** (`P0-01`, `P0-02`, `P0-03`)
- **Confirmed P1 Findings:** **19** (`P1-01`–`P1-19`)
- **False Positives:** **0**
  - *Note on `P0-01` (`community_join_requests_update`):* Verified PostgreSQL semantics—omitting `WITH CHECK` on `FOR UPDATE` causes PostgreSQL to default `WITH CHECK` to the `USING` expression (`user_id = auth.uid() OR ...`), which remains true when an applicant updates `status` to `'accepted'`. Vulnerability confirmed.
  - *Note on `P1-06` (`user_follows`):* Verified `202612020002_tighten_user_follows_rls.sql` only tightened `SELECT` (`user_follows_read_own_relations`); `INSERT` and `UPDATE` policies from `202612010002_user_follows.sql` remain unguarded. Vulnerability confirmed.
- **Unverified Remote / External Items:** **5** (remote DB objects created outside `supabase/migrations/`, pgTAP runtime execution, Deno Edge Function runtime checks, `keytool` APK signature inspection, physical-device WebRTC/FCM/R8 testing).

### Classification Breakdown (P0 & P1)
- **Confirmed Security Vulnerabilities:** `P0-01`, `P1-01`, `P1-02`, `P1-04`, `P1-05`, `P1-06`, `P1-07`
- **Confirmed Functional / Reliability Defects:** `P0-03`, `P1-03`, `P1-09`, `P1-10`, `P1-13`, `P1-14`, `P1-15`, `P1-16`, `P1-17`, `P1-18`
- **Confirmed Performance / Scalability / Architecture Defects:** `P0-02`, `P1-08`, `P1-11`, `P1-12`, `P1-19`

---

## 2. Prioritized Remediation Batches

Fixes are ordered strictly by risk and dependency:
1. **Batch 1 — Authentication & Client Route Authorization**
2. **Batch 2 — Supabase RLS, Private User Data & Migration Hygiene**
3. **Batch 3 — Storage Security & Account Deletion Cleanup**
4. **Batch 4 — Messaging & Calling Security (WebRTC + FCM)**
5. **Batch 5 — Session, Token & Edge Function Hardening**
6. **Batch 6 — Application Stability, Leaks & Error States**
7. **Batch 7 — Pagination, Realtime Filtering & Scalability**
8. **Batch 8 — Billing & Subscriptions**
9. **Batch 9 — Privacy, Compliance & Android Release Hardening**

---

### Batch 1 — Authentication & Client Route Authorization (Priority 1)

#### `P1-01`: Remove/Gate Auth Bypass & Enforce Route Guards
- **Files Affected:** `lib/features/auth/screens/welcome_screen.dart` (`lines 294–307`), `lib/core/routes/app_routes.dart` (`lines 79–441`)
- **Proposed Change:** Wrap `'Explore App Demo Directly →'` in `if (kDebugMode)` (or remove from release UI). Add an auth guard in `AppRoutes.onGenerateRoute` redirecting unauthenticated access on protected routes to `WelcomeScreen`.
- **Dependencies:** `AuthService.instance.isAuthenticated` / `Supabase.instance.client.auth.currentSession`.
- **Migration Requirements:** None.
- **Security Impact:** Eliminates unauthenticated entry into `MainShell` and protected screens in production builds.
- **Regression Risks:** Existing widget tests (`widget_test.dart`, `discover_screen_test.dart`) that pump routes without a mock session may need auth-stubbing or explicit public-route allowlisting.
- **Required Tests:** Widget tests verifying unauthenticated navigation to `RouteNames.mainShell` / `RouteNames.chats` / `RouteNames.settings` redirects to `WelcomeScreen`, while `WelcomeScreen` demo button is absent when `!kDebugMode`.
- **Rollback Strategy:** Revert changes to `welcome_screen.dart` and `app_routes.dart`.

#### `P1-03`: Complete Password Reset Flow
- **Files Affected:** `lib/core/services/auth_service.dart` (`lines 139–144`), `lib/main.dart`, new `lib/features/auth/screens/reset_password_screen.dart`, `lib/core/routes/app_routes.dart`
- **Proposed Change:** Listen to `Supabase.instance.client.auth.onAuthStateChange` for `AuthChangeEvent.passwordRecovery` and navigate via `navigatorKey` to a `ResetPasswordScreen` calling `client.auth.updateUser(UserAttributes(password: newPassword))`.
- **Dependencies:** `AndroidManifest.xml` (`com.connect.vyom://login-callback` deep link already registered).
- **Migration Requirements:** None.
- **Security Impact:** Completes account recovery securely without workarounds; validate password strength and clear recovery state after update.
- **Regression Risks:** Low; ensure normal `signedIn` events do not trigger the recovery screen.
- **Required Tests:** Unit/widget test simulating `AuthChangeEvent.passwordRecovery` and verifying `ResetPasswordScreen` navigation and `updateUser` invocation.
- **Rollback Strategy:** Remove listener and recovery route.

---

### Batch 2 — Supabase RLS, Private User Data & Migration Hygiene (Priority 2)

#### `P1-10`: Reconcile Duplicate Migration Prefix `202612030001`
- **Files & DB Objects Affected:** `supabase/migrations/202612030001_chat_partner_profiles_rpc.sql`, `supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql`, `supabase_migrations.schema_migrations`
- **Proposed Change:** Query remote `supabase_migrations.schema_migrations` first. Rename the unapplied (or later) file to a unique timestamp (e.g., `202612030007_...`) or record/reconcile via `supabase migration repair`.
- **Dependencies:** Remote DB operator verification of applied migration versions.
- **Migration Requirements:** No schema DDL change; metadata/filename reconciliation only.
- **Security Impact:** Ensures deterministic rollout of all RLS/RPC migrations across environments.
- **Regression Risks:** Renaming an already-applied migration breaks `supabase db push` unless `schema_migrations` is aligned.
- **Required Tests:** `supabase db reset` on a clean/staging database.
- **Rollback Strategy:** Restore original filename / `schema_migrations` entry.

#### `P0-01` & `P1-05`: Fix `public.community_join_requests` `INSERT` and `UPDATE` RLS
- **Files & DB Objects Affected:** New SQL migration; `public.community_join_requests`, policies `community_join_requests_insert`, `community_join_requests_update` (originally in `202612020004_community_circles_geo_admin.sql:57-92`)
- **Proposed Change:**
  - Replace `community_join_requests_insert` to require `status = 'pending'` for `request_type = 'application'`.
  - Replace `community_join_requests_update` with separate applicant and admin policies: applicants may only update their own pending row to `status = 'cancelled'` (preserving `community_id`, `user_id`, `request_type`); only active `admin`/`owner`/`moderator` members may set `status IN ('accepted', 'rejected')`.
- **Dependencies:** `public.community_members`.
- **Migration Requirements:** Forward-only SQL migration (`DROP POLICY` + `CREATE POLICY`).
- **Security Impact:** Closes **P0** self-approval privilege escalation.
- **Regression Risks:** If client code directly updates other columns on `community_join_requests`, ensure `WITH CHECK` permits valid applicant edits (e.g., cancelling).
- **Required Tests:** pgTAP tests for applicant `INSERT` with `status='accepted'` (fail), applicant `UPDATE` to `status='accepted'` (fail), applicant `UPDATE` to `status='cancelled'` (pass), admin `UPDATE` to `'accepted'` (pass).
- **Rollback Strategy:** Restore prior policy definitions (not recommended in production).

#### `P1-06`: Lock Down `public.user_follows` Against Blocks & Private Profiles
- **Files & DB Objects Affected:** New SQL migration; `public.user_follows` (`202612010002_user_follows.sql`)
- **Proposed Change:** `REVOKE UPDATE ON TABLE public.user_follows FROM authenticated;`. Update `user_follows_insert_own` to reject follows when blocked (`explore_user_controls`) or when target is private without an accepted request/follow-request RPC.
- **Dependencies:** `public.explore_user_controls`, `public.profiles` (`is_private`).
- **Migration Requirements:** Forward-only SQL migration.
- **Security Impact:** Prevents blocked users from following blockers and prevents bypassing private-account follow approval.
- **Regression Risks:** Verify Flutter follow flow in `database_service.dart` does not issue `UPDATE` on `user_follows` (only `INSERT`/`DELETE`).
- **Required Tests:** pgTAP tests for follow while blocked (fail), follow private profile directly (fail), normal public follow (pass).
- **Rollback Strategy:** Re-grant/restore prior `INSERT` policy via migration.

#### `P1-07`: Add Block & Privacy Filtering to `nearby_*` RPCs (and `discoverable_profiles_v2`, `P2-01`)
- **Files & DB Objects Affected:** New SQL migration; `public.nearby_profiles_v1`, `public.nearby_community_posts_v1`, `public.nearby_vyom_reels_v1`, `public.discoverable_profiles_v2`
- **Proposed Change:** Add bidirectional `NOT EXISTS` block checks against `explore_user_controls`, `is_current_member_active()`, `age >= 18`, and `profile_visibility.discoverability` checks to `nearby_profiles_v1` and `discoverable_profiles_v2` (plus `security_invoker = true` on the view if compatible with caller grants).
- **Dependencies:** `public.explore_user_controls`, `public.profile_visibility`.
- **Migration Requirements:** Forward-only `CREATE OR REPLACE FUNCTION` / `ALTER VIEW`.
- **Security Impact:** Prevents blocked users from discovering blockers or inferring their `distance_km`.
- **Regression Risks:** Ensure `nearby_profiles_v1` still returns `is_official` and `is_premium` fields added in `202612030006`.
- **Required Tests:** pgTAP tests verifying blocked pairs are excluded from all three `nearby_*` RPCs and `discoverable_profiles_v2`.
- **Rollback Strategy:** `CREATE OR REPLACE FUNCTION` reverting to `202612030006` / `202605120001`.

#### `P1-08`: Remove Advisory Locks from `SELECT`-Path `vyom_can_message_user_v1`
- **Files & DB Objects Affected:** New SQL migration; `public.vyom_can_message_user_v1(uuid)` (`20261205161600:178-201`)
- **Proposed Change:** Remove `PERFORM public.vyom_lock_user_pair_v1(...)` from `vyom_can_message_user_v1` so `SELECT` RLS policies and `STABLE` functions (`get_chat_partner_profiles_v1`) are lock-free. Keep `vyom_lock_user_pair_v1` inside write-path `SECURITY DEFINER` RPCs (`vyom_start_call_v1`, `send_message`, `set_explore_user_control`).
- **Dependencies:** `conversations`, `messages`, `realtime.messages`, `storage.objects`, `get_chat_partner_profiles_v1`.
- **Migration Requirements:** Forward-only `CREATE OR REPLACE FUNCTION`.
- **Security Impact:** Eliminates read-path lock contention/deadlock vector without weakening block enforcement.
- **Regression Risks:** Write RPCs must explicitly invoke `vyom_lock_user_pair_v1` before calling `vyom_can_message_user_v1`.
- **Required Tests:** Re-run all 87 assertions in `supabase/tests/chat_authorization.test.sql` + concurrent read/write test.
- **Rollback Strategy:** Restore `vyom_can_message_user_v1` from `20261205161600`.

*Note: `P2-02` (block check in `delete_conversation_messages_v1` / `set_conversation_auto_delete_v1`), `P2-03` (`calls_read_participant` block check), and `P2-13` (`apply_to_community_v1` server-side geo) should be bundled into Batch 2.*

---

### Batch 3 — Storage Security & Account Deletion Cleanup (Priority 3)

#### `P1-09`: Allow Owners to Delete Legacy Private Profile Photos
- **Files & DB Objects Affected:** New SQL migration; `storage.objects` policy `vyom_photos_media_delete_guard_v1` (`202612060001:825-837`)
- **Proposed Change:** Update `vyom_photos_media_delete_guard_v1` so authenticated owners can delete their own objects even when indexed in `vyom_private_profile_media_objects`.
- **Dependencies:** `public.vyom_photos_upload_allowed_v1`, `public.vyom_private_profile_photo_object_v1`.
- **Migration Requirements:** Forward-only `DROP POLICY` + `CREATE POLICY` on `storage.objects`.
- **Security Impact:** Restores user control over deleting their own private media while keeping third-party deletion blocked.
- **Regression Risks:** Low; verify non-owners still receive 403/RLS denial on `DELETE`.
- **Required Tests:** Storage RLS test for owner vs non-owner `DELETE`.
- **Rollback Strategy:** Restore `vyom_photos_media_delete_guard_v1` from `202612060001`.

*Bundle with `P2-04` (private `community_posts`/`vyom_reels` media protection), `P2-05` (`verification-docs` `file_size_limit`), `P2-06` (legacy `chat/chat_<uid>_*` cleanup in `delete-account`), `P2-08` (clear `SharedPreferences` on logout/deletion), and `P3-01` (`ON DELETE CASCADE` on `vyom_private_profile_media_objects`).*

---

### Batch 4 — Messaging & Calling Security (WebRTC + FCM) (Priority 4)

#### `P1-16`: Restore Advisory Locks in `vyom_start_call_v1` & Client Debounce
- **Files & DB Objects Affected:** New SQL migration (`public.vyom_start_call_v1`), `lib/features/chat/screens/individual_chat_screen.dart` (`lines 219–283`)
- **Proposed Change:** Restore `PERFORM public.vyom_lock_user_pair_v1(v_caller_id, p_receiver_id);` inside `vyom_start_call_v1` before the active-call `EXISTS` check. Add an `_isStartingCall` guard in `IndividualChatScreen._startCall()`.
- **Dependencies:** `public.vyom_lock_user_pair_v1`, `public.calls`.
- **Migration Requirements:** Forward-only `CREATE OR REPLACE FUNCTION`.
- **Security Impact:** Prevents concurrent/duplicate active calls and call-state race conditions.
- **Regression Risks:** Low; lock is scoped to the pair of UUIDs and released on transaction commit.
- **Required Tests:** Concurrent `vyom_start_call_v1` test + widget test for double-tap prevention.
- **Rollback Strategy:** Restore `vyom_start_call_v1` from `20261205161600`.

#### `P1-17`: Fix FCM Token Multi-Account Collision & Offline Logout Leak
- **Files & DB Objects Affected:** New SQL migration (`public.vyom_register_call_push_token_v1`), `lib/core/services/call_push_notification_service.dart` (`lines 250–264`), `lib/core/services/auth_service.dart` (`lines 116–123`)
- **Proposed Change:**
  1. In `AuthService.signOut()`, call `FirebaseMessaging.instance.deleteToken()` (best-effort) in addition to `unregisterCurrentToken()`.
  2. In `CallPushNotificationService.unregisterCurrentToken()`, fetch `FirebaseMessaging.instance.getToken()` if `_registeredToken` is null in memory.
  3. In `vyom_register_call_push_token_v1`, allow `ON CONFLICT (token) DO UPDATE SET user_id = EXCLUDED.user_id, updated_at = pg_catalog.now()` so a valid authenticated user on the physical device reclaims the device token cleanly.
- **Dependencies:** `public.call_push_tokens`.
- **Migration Requirements:** Forward-only `CREATE OR REPLACE FUNCTION`.
- **Security Impact:** Stops User A from receiving incoming call pushes after offline logout and unblocks User B on the same device.
- **Regression Risks:** Ensure FCM token ownership cannot be hijacked remotely (FCM tokens are device-scoped secrets issued by Google Play Services).
- **Required Tests:** Multi-account sign-out (offline) + sign-in push token registration test.
- **Rollback Strategy:** Restore `vyom_register_call_push_token_v1` from `202612050003`.

#### `P1-18`: Fix Notification Tap Stack Wipe & Cold-Start Race
- **Files & DB Objects Affected:** `lib/core/services/call_push_notification_service.dart` (`lines 218–231`), `lib/features/main_shell.dart` (`lines 69–71, 185`)
- **Proposed Change:** Check `Supabase.instance.client.auth.currentUser != null` *before* calling `_queueIncomingCall(callId)`. If `MainShell` is already mounted, switch/surface the incoming call without `pushNamedAndRemoveUntil(..., (_) => false)`. On cold start, process `_pendingCallId` in `MainShell` even before `AppLifecycleState.resumed` settles if the widget is mounted and active.
- **Dependencies:** `MainShell`, `CallScreen`.
- **Migration Requirements:** None.
- **Security Impact:** Prevents unauthenticated call queueing and avoids dropping active `CallScreen` / chat state.
- **Regression Risks:** Test both cold-start (terminated app) and warm-start (backgrounded / active chat) notification taps.
- **Required Tests:** Widget/integration tests for cold-start and warm-start `_handleCallTap`.
- **Rollback Strategy:** Revert `call_push_notification_service.dart` and `main_shell.dart`.

*Bundle with WebRTC/FCM P2 fixes: `P2-20` (cancel `_iceRestartTimer`/`_statsTimer` in `dispose()`), `P2-21` (Bluetooth preference + `Permission.bluetoothConnect`), `P2-22` (ICE restart candidate queue & attempt reset), `P2-23` (skip signaling reconnect on early `start()` failure), `P2-24` (`onTaskRemoved()` in `CallForegroundService.kt`), `P2-25` (`dismiss` push on `missed`/`failed`).*

---

### Batch 5 — Session, Token & Edge Function Hardening (Priority 5)

#### `P1-02`: Wire `FlutterSecureStorage` for Supabase Auth Session Persistence
- **Files & DB Objects Affected:** `lib/core/services/auth_service.dart` (`lines 51–61`), new `lib/core/services/secure_local_storage.dart`
- **Proposed Change:** Implement a `LocalStorage` adapter using `FlutterSecureStorage` (Android `EncryptedSharedPreferences` / Keystore) and pass it to `FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce, localStorage: SecureLocalStorage())`. Include a one-time migration from legacy `SharedPreferences` session key if present.
- **Dependencies:** `flutter_secure_storage: ^9.2.2` (already in `pubspec.yaml`).
- **Migration Requirements:** None.
- **Security Impact:** Encrypts persisted JWTs and refresh tokens at rest.
- **Regression Risks:** Existing logged-in users could be signed out on upgrade unless the one-time `SharedPreferences` → `FlutterSecureStorage` migration runs.
- **Required Tests:** Unit tests for `SecureLocalStorage` read/write/delete and legacy session migration.
- **Rollback Strategy:** Revert `localStorage` option in `AuthService.initialize()`.

*Bundle with `P2-07` (`android:allowBackup="false"`), `P2-09` (normalize auth/reset error messages), `P2-14` (`ai-wingman` prompt injection sanitization, rate limit, `x-goog-api-key` header), `P2-15` (`send-incoming-call-notification` `dismiss` rate limit), and `P2-16` (`delete-account` / `call-turn-credentials` rate limits).*

---

### Batch 6 — Application Stability, Leaks & Error States (Priority 6)

#### `P1-14` & `P1-15`: Fix Controller Leak & Swallowed Exceptions
- **Files & DB Objects Affected:** `lib/features/vibe/screens/vibe_screen.dart` (`lines 650–655, 943–944`), `profile_screen.dart:176`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364`
- **Proposed Change:** Extract Vibe comments sheet into a `StatefulWidget` that disposes `commentCtrl` in `dispose()`. Add explicit `_errorMessage` + retry UI on failed data loads and snackbars on failed mutations (e.g., avatar upload).
- **Dependencies:** None.
- **Migration Requirements:** None.
- **Security Impact:** None directly; improves reliability and prevents silent failures.
- **Regression Risks:** Low; ensure existing widget tests (`vibe_feed_ranker_test.dart`, `discover_screen_test.dart`) pass with new error states.
- **Required Tests:** Widget tests for comment sheet disposal and error/retry rendering.
- **Rollback Strategy:** Revert affected screen files.

#### `P1-11` & `P1-12`: Incremental Decomposition of `DatabaseService` (4,880 Lines)
- **Files & DB Objects Affected:** `lib/core/services/database_service.dart` and `lib/features/*/services/`
- **Proposed Change:** Incrementally split `DatabaseService` into domain-scoped services/repositories (`ProfileRepository`, `ChatRepository`, `CommunityRepository`, `VibeRepository`, `CallRepository`) behind existing `DatabaseService` facades so callers don't break in one big bang.
- **Dependencies:** All feature screens.
- **Migration Requirements:** None.
- **Security Impact:** Reduces accidental query/auth regressions.
- **Regression Risks:** Moderate if done all at once; mitigate by keeping delegating methods on `DatabaseService` during transition.
- **Required Tests:** Existing 94-test suite + new repository unit tests.
- **Rollback Strategy:** Keep facade methods intact per PR.

---

### Batch 7 — Pagination, Realtime Filtering & Scalability (Priority 7)

#### `P0-02`: Paginate `DatabaseService.fetchDiscoverProfiles()`
- **Files & DB Objects Affected:** `lib/core/services/database_service.dart` (`lines 145–165`) and callers (`discover_screen.dart`, `vibe_screen.dart`, `vyom_ai_screen.dart`, `double_date_screen.dart`, `mystery_match_screen.dart`, `secret_crush_screen.dart`, `report_user_screen.dart`, `travel_mode_screen.dart`)
- **Proposed Change:** Add `{int limit = 20, int offset = 0}` to `fetchDiscoverProfiles()` using `.range(offset, offset + limit - 1)` on both `discoverable_profiles_v2` and fallback `profiles`. Implement incremental page loading in `DiscoverScreen` / `VibeScreen`.
- **Dependencies:** `discoverable_profiles_v2` index on `created_at` (verify on remote DB).
- **Migration Requirements:** None (verify index on remote DB).
- **Security Impact:** Prevents client/server DoS via unbounded table scans.
- **Regression Risks:** Callers expecting the full list (e.g., `ReportUserScreen` search) should switch to server-side filtered/search queries with `.limit(20)`.
- **Required Tests:** Unit test verifying `.range()` bounds and widget test for Discover/Vibe pagination.
- **Rollback Strategy:** Temporarily increase default `limit` if a caller relies on larger initial batch.

#### `P1-19`: Filter Realtime `messages` Subscriptions & Eliminate Redundant Polling
- **Files & DB Objects Affected:** `lib/features/main_shell.dart` (`lines 355–363`), `lib/core/services/database_service.dart` (`lines 1581–1595`), `lib/features/chats/screens/chats_screen.dart` (`lines 47–57`), `lib/features/vibe/screens/vibe_screen.dart` (`lines 231–234`)
- **Proposed Change:** Scope Realtime subscriptions where supported or use private per-user notification channels, remove the 60s `Timer.periodic` poll in `ChatsScreen` when Realtime is subscribed (keep only as disconnected fallback), and debounce `VibeScreen` resume refreshes (e.g., min 60s cooldown).
- **Dependencies:** Supabase Realtime configuration.
- **Migration Requirements:** None.
- **Security Impact:** Reduces unnecessary data churn.
- **Regression Risks:** Ensure unread badge still updates on incoming messages when Realtime reconnects.
- **Required Tests:** Lifecycle/debounce unit tests and Realtime subscription count verification.
- **Rollback Strategy:** Revert subscription/timer changes.

*Bundle with `P2-26` (`ChatsScreen` `ListView` virtualization, Vibe pagination, replacing 9 raw `Image.network` calls with `VyomNetworkImage`, `connectivity_plus` offline banner, client action throttling).*

---

### Batch 8 — Billing & Subscriptions (Priority 8)

#### `P0-03`: Resolve Google Play Billing / Paywall Status (+ `P2-17` UI Fix)
- **Files & DB Objects Affected:** `pubspec.yaml`, `lib/features/subscriptions/screens/paywall_screen.dart`, `lib/features/subscriptions/screens/subscription_tiers_screen.dart` (`lines 104, 155`), plus new server-side entitlement table & Play verification Edge Function (if launching paid tiers)
- **Proposed Change:**
  - **Option A (Fastest to Safe Release):** Remove/hide commercial subscription upgrade prompts and pricing claims for initial free launch until billing is ready.
  - **Option B (Full Monetization):** Integrate `in_app_purchase`, implement Google Play Developer API receipt verification in a Supabase Edge Function, persist server-verified entitlements, and fix hardcoded `Colors.white` / `Colors.white24` in `subscription_tiers_screen.dart`.
- **Dependencies:** Google Play Console app & product IDs, service account credentials.
- **Migration Requirements:** New `subscriptions` / `entitlements` table + RLS if Option B is chosen.
- **Security Impact:** Prevents client-side entitlement spoofing and Play Store policy violations.
- **Regression Risks:** Update `test/subscription_tiers_screen_test.dart` to match chosen option.
- **Required Tests:** Play Billing sandbox purchase, renewal, and restore tests (Option B) or UI visibility tests (Option A).
- **Rollback Strategy:** Feature-flag subscription entry points via remote config (`app_remote_config`).

---

### Batch 9 — Privacy, Compliance & Android Release Hardening (Priority 9)

#### `P1-13`: Wire Terms of Service & Privacy Policy Links in Onboarding (+ `P2-18`, `P2-10`, `P2-11`, `P1-04`, `P3-03`)
- **Files & DB Objects Affected:**
  - `lib/features/onboarding/screens/step01_account_setup_screen.dart` (`lines 388–402`) — wire `onLinkTap` to `CodexScreen`.
  - `lib/features/onboarding/screens/step15_consent_screen.dart` — link to full `CodexScreen` policies.
  - `lib/core/ai/ai_consent_manager.dart` — hydrate consents from Supabase on login.
  - `lib/features/privacy/screens/privacy_center_screen.dart` — replace world-readable Downloads JSON export with OS share sheet / temp scoped file.
  - `android/app/build.gradle.kts` (`lines 78–84`) + new `android/app/proguard-rules.pro` — enable `isMinifyEnabled = true` and `isShrinkResources = true` (`P1-04`).
  - `android/app/src/main/AndroidManifest.xml` — set `android:allowBackup="false"` (`P2-07`), `android:usesCleartextTraffic="false"` (`P3-03`), and configure Verified App Links (`P2-12`).
- **Dependencies:** WebRTC / Firebase / Supabase ProGuard keep rules; `assetlinks.json` hosted on web domain for App Links.
- **Migration Requirements:** None.
- **Security Impact:** Protects release binary with R8, prevents unencrypted backup/cleartext exposure, and ensures legal consent compliance.
- **Regression Risks:** **High for R8 (`P1-04`)** if keep rules for `flutter_webrtc`, `firebase_messaging`, or `supabase_flutter` are incomplete—must be tested on a physical Android device before release.
- **Required Tests:** Full R8 release APK physical-device QA (auth, Google Sign-In, WebRTC voice/video call, FCM background wakeup, onboarding links).
- **Rollback Strategy:** Keep `proguard-rules.pro` modular; disable `isMinifyEnabled` only if a third-party plugin blocker is discovered while tuning keep rules.

---

## 3. Final Verification & Next-Step Summary

- **Confirmed P0 Count:** **3**
- **Confirmed P1 Count:** **19**
- **False-Positive Count:** **0**
- **Unverified Count:** **5** (remote DB objects outside migrations, pgTAP execution, Deno runtime checks, `keytool` cert print, physical-device WebRTC/FCM/R8 testing)

### Recommended First Implementation Batch
Start with **Batch 1 + Batch 2** (Authentication & RLS/Data Security):
1. Remove/gate `'Explore App Demo Directly →'` and add route auth guards (`P1-01`), plus complete password recovery (`P1-03`).
2. Reconcile duplicate migration `202612030001` (`P1-10`) against remote `schema_migrations`, then author a single atomic SQL migration fixing `community_join_requests` (`P0-01`, `P1-05`), `user_follows` (`P1-06`), `nearby_*` RPCs + `discoverable_profiles_v2` (`P1-07`, `P2-01`), and lock-free read-path `vyom_can_message_user_v1` (`P1-08`).

*Awaiting explicit approval before modifying any source code or migrations.*

# VYOM — Batch 1 & Batch 2 Implementation & Verification Report

**Date:** December 6, 2026  
**Scope:** Batch 1 (Authentication Security) & Batch 2 (Supabase Authorization, Database Security & Discover Pagination)  
**Status:** Local Flutter analysis, formatting, and 100 unit/widget tests **PASS**. Remote/local SQL pgTAP execution **NOT VERIFIED** (requires PostgreSQL/pgTAP environment). **App is NOT yet production-ready** (Batches 3–9 remain).

---

## 1. Modified & New Files

### Modified Files
1. [welcome_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/auth/screens/welcome_screen.dart) — Gated `'Explore App Demo Directly →'` behind `if (kDebugMode)` so it is absent in release/profile builds (`P1-01`).
2. [route_names.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/routes/route_names.dart) — Added `RouteNames.resetPassword` (`'/reset-password'`) (`P1-03`).
3. [app_routes.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/routes/app_routes.dart) — Added authentication-aware route guards (`_publicRoutes`, `_authEntryRoutes`, `RouteNames.resetPassword` session check, `@visibleForTesting testAuthOverride`) preventing unauthenticated access to protected routes and preventing authenticated users from entering `welcome` without redirect loops (`P1-01`).
4. [auth_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/auth_service.dart) — Added `onAuthStateChange` listener (`handleAuthStateChange`) for `AuthChangeEvent.passwordRecovery`, `isPasswordRecoveryPending`, `clearPasswordRecovery()`, and `updatePassword()` (`P1-03`).
5. [splash_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/auth/screens/splash_screen.dart) — Added cold-start `isPasswordRecoveryPending` check in `_navigateNext()` before routing to `mainShell` / `onboardingFlow` (`P1-03`).
6. [database_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/database_service.dart) — Added `normalizeDiscoverPageRange(limit, offset)` and bounded `.order('created_at', ascending: false).order('id', ascending: false).range(page.start, page.end)` pagination to `fetchDiscoverProfiles()` (`P0-02`).
7. [profile_media_detail_test.dart](file:///c:/Users/Administrator/Desktop/Vyom/test/profile_media_detail_test.dart) — Set `AppRoutes.testAuthOverride = true` with `addTearDown` so the protected-route test runs under the new auth guard.

### New Files
1. [reset_password_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/auth/screens/reset_password_screen.dart) — Password recovery form with validation, loading state, expired-session detection, and `AuthException` handling (`P1-03`).
2. [202612061001_batch2_authorization_and_discover_pagination.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612061001_batch2_authorization_and_discover_pagination.sql) — Forward-only SQL migration for Batch 2.
3. [batch2_authorization.test.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/tests/batch2_authorization.test.sql) — pgTAP authorization test suite (10 assertions).
4. [batch1_batch2_regression_test.dart](file:///c:/Users/Administrator/Desktop/Vyom/test/batch1_batch2_regression_test.dart) — Flutter regression tests (6 tests covering auth route guards, `passwordRecovery`, `ResetPasswordScreen`, `kDebugMode` gate, and `normalizeDiscoverPageRange`).

---

## 2. Migration Details

### [202612061001_batch2_authorization_and_discover_pagination.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612061001_batch2_authorization_and_discover_pagination.sql)
Forward-only, non-destructive migration preserving existing data and backward compatibility:
1. **`public.community_join_requests` (`P0-01`, `P1-05`):**
   - `community_join_requests_insert`: Enforces `status = 'pending'` for both `application` and `invitation` inserts.
   - `community_join_requests_applicant_cancel`: Applicants may only update their own `pending` `application` rows to `status = 'cancelled'`.
   - `community_join_requests_admin_update`: Only active `admin`/`owner`/`moderator` members of the community may update requests (`status IN ('pending', 'accepted', 'rejected', 'cancelled')`).
2. **`public.user_follows` (`P1-06`):**
   - `REVOKE UPDATE ON TABLE public.user_follows FROM authenticated;` and dropped `user_follows_update_own`.
   - `user_follows_insert_own`: Enforces `follower_id = auth.uid()`, `target_id <> auth.uid()::text`, no bidirectional block in `explore_user_controls`, and rejects direct follows of suspended or private profiles unless an accepted `friend_requests` row exists.
   - `SELECT` (`user_follows_read_own_relations`) and `DELETE` (`user_follows_delete_own`) remain intact.
3. **Messaging Authorization & Advisory Locks (`P1-08`):**
   - `vyom_can_message_user_v1(uuid)`: Marked `STABLE`, removed `vyom_lock_user_pair_v1` from the read path while preserving all block and private-profile checks.
   - `vyom_get_or_create_conversation(uuid)`: Explicitly acquires `vyom_lock_user_pair_v1(my_id, partner_id)` before `vyom_can_message_user_v1` and conversation creation.
4. **Nearby RPCs & `discoverable_profiles_v2` (`P1-07`, `P2-01`):**
   - `nearby_profiles_v1`, `nearby_community_posts_v1`, `nearby_vyom_reels_v1`: All `STABLE SECURITY DEFINER SET search_path = ''`, require `auth.uid() IS NOT NULL`, exclude bidirectional blocks in `explore_user_controls`. `nearby_profiles_v1` additionally enforces `is_current_member_active()`, `profile_type = 'real_user'`, `age >= 18`, `is_private = false`, and `profile_visibility.discoverability`.
   - `discoverable_profiles_v2`: Excludes bidirectional blocks in `explore_user_controls`.
5. **Discover Pagination Index (`P0-02`):**
   - `CREATE INDEX IF NOT EXISTS profiles_created_at_id_desc_idx ON public.profiles (created_at DESC, id DESC);`.

### Duplicate Migration `202612030001` (`P1-10`)
- Existing files `202612030001_chat_partner_profiles_rpc.sql` and `202612030001_fix_personality_source_answers_hash_default.sql` were **not rewritten** per change-control rules because one or both may already be recorded in remote `supabase_migrations.schema_migrations`. See Deployment Instructions below for safe remote reconciliation.

---

## 3. Automated Test & Verification Results

| Check | Exact Command | Executed | Result | Output |
|---|---|---|---|---|
| **Dart Formatting** | `dart format --output=none --set-exit-if-changed lib test` | Yes | **PASS** | `Formatted 226 files (0 changed) in 17.02 seconds.` |
| **Flutter Tests** | `flutter test --no-pub --concurrency=1` | Yes | **PASS** | `07:01 +100: All tests passed!` (94 existing + 6 new regression tests) |
| **Dart Analyze (`lib`)** | `dart analyze lib` | Yes | **PASS** | `Analyzing lib... No issues found!` |
| **Dart Analyze (`test`)** | `dart analyze test` | Yes | **PASS** | `Analyzing test... No issues found!` |
| **SQL Authorization Tests** | `batch2_authorization.test.sql` (pgTAP) | No | **NOT VERIFIED** | No local Docker/PostgreSQL/pgTAP database in this Windows environment |

---

## 4. Security & Regression Review

- **Batch 1 (Auth):**
  - Demo bypass `'Explore App Demo Directly →'` is gated behind `kDebugMode` and excluded from release/profile builds.
  - `AppRoutes.onGenerateRoute` enforces auth checks on all protected routes, redirects unauthenticated users to `WelcomeScreen`, redirects authenticated users off `WelcomeScreen` to `MainShell` (or `ResetPasswordScreen` if `isPasswordRecoveryPending`), and avoids redirect loops.
  - `AuthService` listens to `AuthChangeEvent.passwordRecovery` and `SplashScreen` checks `isPasswordRecoveryPending` to prevent cold-start races; `ResetPasswordScreen` handles loading, validation, expired sessions, and `AuthException`s.
  - Existing login, signup, Google OAuth, and logout remain intact.
- **Batch 2 (Database & Discover):**
  - `community_join_requests` self-approval (`INSERT` and `UPDATE`) is closed in SQL (`WITH CHECK` + split applicant/admin policies).
  - `user_follows` `UPDATE` is revoked and `INSERT` enforces block & private-profile rules.
  - `vyom_can_message_user_v1` no longer takes advisory locks on `SELECT` scans; `vyom_get_or_create_conversation` retains `vyom_lock_user_pair_v1`.
  - `fetchDiscoverProfiles()` defaults to `limit: 20, offset: 0` (clamped `1..50`) with deterministic `(created_at DESC, id DESC)` ordering.

---

## 5. Remaining Risks & Unverified Remote Requirements

1. **SQL & pgTAP Runtime Execution (`NOT VERIFIED`):** `202612061001_batch2_authorization_and_discover_pagination.sql` and `batch2_authorization.test.sql` have not yet been executed against a live PostgreSQL/Supabase instance.
2. **Remote Migration History (`P1-10`):** Remote `supabase_migrations.schema_migrations` must be queried to determine whether both `202612030001_*` migrations were applied before running `supabase db push`.
3. **Unremediated Batches (3–9):** Still open in the broader codebase:
   - `P0-03`: Subscriptions / Google Play Billing (`"Coming Soon"` stubs).
   - `P1-02`: Plaintext `SharedPreferences` session storage (`flutter_secure_storage` not yet wired).
   - `P1-04`: R8/ProGuard minification disabled in `android/app/build.gradle.kts`.
   - `P1-09`, `P1-11`–`P1-19`, plus `P2`/`P3` items in `VYOM_REMEDIATION_ROADMAP.md`.
4. **Discover Callers Pagination UI:** `fetchDiscoverProfiles` now bounds each request to `limit: 20` (up to `50`). Callers such as `DiscoverScreen` currently load page 0 (`limit: 20`); incremental "load more" UI pagination can be added if users swipe past 20 profiles.

---

## 6. Deployment Instructions (When Approved)

1. **Reconcile `202612030001` on Remote/Staging:**
   - Run `SELECT version, name FROM supabase_migrations.schema_migrations WHERE version LIKE '20261203%';` on staging/remote.
   - If only one `202612030001` is recorded, rename the unapplied file to a unique timestamp (e.g., `202612030007_...`) before pushing. If both were applied manually, use `supabase migration repair` per Supabase CLI docs.
2. **Test in Staging First:**
   - Apply `202612061001_batch2_authorization_and_discover_pagination.sql` to staging.
   - Run `supabase/tests/batch2_authorization.test.sql` and `supabase/tests/chat_authorization.test.sql` via `supabase test db`.
3. **Build & Verify Flutter Client:**
   - Run `flutter build apk --release` and test login, signup, logout, password recovery deep link, Discover, Community join requests, Follow/Unfollow, and Private Messaging on a physical device.

---

## 7. Rollback Instructions

- **Flutter Client (Batch 1 + `fetchDiscoverProfiles`):** Revert the modified Dart files (`welcome_screen.dart`, `route_names.dart`, `app_routes.dart`, `auth_service.dart`, `splash_screen.dart`, `database_service.dart`) and remove `reset_password_screen.dart` / `batch1_batch2_regression_test.dart`.
- **Database (Batch 2):** Author a forward-only rollback migration restoring the prior policy/function definitions from `202612020004`, `202612010002`, `20261205161600`, `202605120001`, `202612030006`, and `202612030004` if a regression is observed in staging.

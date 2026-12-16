# VYOM — Batch 2 Independent SQL Security Verification

**Verification Date:** December 6, 2026  
**Files Verified (Read-Only):**
- [202612061001_batch2_authorization_and_discover_pagination.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612061001_batch2_authorization_and_discover_pagination.sql)
- [batch2_authorization.test.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/tests/batch2_authorization.test.sql)

**Execution Status:** **NOT VERIFIED (Static SQL Verification Only)** — `psql`, `supabase`, and `docker` are not installed in this Windows environment (`Get-Command psql, supabase, docker` exited with code 1). No database was connected to or modified.

---

## 1. Automated / Local Tooling Check

| Check | Command | Executed | Result | Notes |
|---|---|---|---|---|
| **Local DB / CLI Availability** | `Get-Command psql, supabase, docker` | Yes | **Unavailable** | Exited with code 1; no `psql`, `supabase`, or `docker` on `PATH`. |
| **pgTAP Execution (`batch2_authorization.test.sql`)** | `supabase test db` | No | **NOT VERIFIED** | Cannot run without local PostgreSQL + pgTAP or disposable staging DB. |
| **pgTAP Execution (`chat_authorization.test.sql`)** | `supabase test db` | No | **NOT VERIFIED** | Same environmental limitation. |

---

## 2. Migration Review (`202612061001_batch2_authorization_and_discover_pagination.sql`)

### 2.1 Syntax & PostgreSQL Compatibility
- Valid PostgreSQL 15/16 DDL/DML/PLpgSQL syntax throughout.
- Forward-only and non-destructive: uses `DROP POLICY IF EXISTS` + `CREATE POLICY`, `CREATE OR REPLACE FUNCTION`, `CREATE OR REPLACE VIEW`, and `CREATE INDEX IF NOT EXISTS`. Preserves all existing user data.
- Migration timestamp `202612061001` is unique and ordered after all 36 existing migrations (`202605120001` through `202612060003`).

### 2.2 Security & Authorization Verification

| Requirement | Status | Verification Details |
|---|---|---|
| **Community Self-Approval Prevention (`P0-01`, `P1-05`)** | **Verified in SQL** | `community_join_requests_insert` requires `status = 'pending'`. `community_join_requests_update` is split into `community_join_requests_applicant_cancel` (applicant can only update own `pending` `application` to `'cancelled'`) and `community_join_requests_admin_update` (only active `admin`/`owner`/`moderator` in `community_members` can update). Both `USING` and `WITH CHECK` are explicitly defined. *(See Issue `SQL-01` below regarding `'cancelled'` in the table `CHECK` constraint.)* |
| **Follow Relationship Ownership (`P1-06`)** | **Verified in SQL** | `REVOKE UPDATE ON TABLE public.user_follows FROM authenticated;` and `DROP POLICY IF EXISTS user_follows_update_own` prevent row mutation. `user_follows_insert_own` enforces `follower_id = auth.uid()`, `target_id <> auth.uid()::text`, no bidirectional block in `explore_user_controls`, and blocks direct follows of suspended or private profiles unless an accepted `friend_requests` row exists. `SELECT` (`user_follows_read_own_relations`) and `DELETE` (`user_follows_delete_own`) remain intact. |
| **Messaging Authorization & Advisory Locks (`P1-08`)** | **Verified in SQL** | `vyom_can_message_user_v1(uuid)` is `STABLE SECURITY DEFINER SET search_path = ''` and no longer calls `vyom_lock_user_pair_v1` on read/SELECT paths, while preserving block, profile-existence, private-profile, and `friend_requests` checks. `vyom_get_or_create_conversation(uuid)` explicitly calls `vyom_lock_user_pair_v1(my_id, partner_id)` before `vyom_can_message_user_v1` and conversation insert. |
| **Nearby RPC Authorization (`P1-07`)** | **Verified in SQL** | `nearby_profiles_v1`, `nearby_community_posts_v1`, and `nearby_vyom_reels_v1` are `STABLE SECURITY DEFINER SET search_path = ''`, require `auth.uid() IS NOT NULL`, and exclude bidirectional blocks in `explore_user_controls`. `nearby_profiles_v1` also enforces `is_current_member_active()`, `profile_type = 'real_user'`, `age >= 18`, `is_private = false`, and `profile_visibility.discoverability`. Prior `REVOKE ALL ... FROM PUBLIC, anon` and `GRANT EXECUTE ... TO authenticated` from `202605120001` remain in effect. |
| **Discoverable Profile Visibility (`P2-01`)** | **Partially Verified** | `discoverable_profiles_v2` adds bidirectional block filtering against `explore_user_controls` (`control = 'block'`). However, it still relies on external `is_current_member_active()` and `is_active_discoverable_auth_profile(id)` (not defined in `supabase/migrations/`) and does not set `security_invoker = true`. |
| **Discover Pagination & Indexing (`P0-02`)** | **Verified in SQL** | Adds `CREATE INDEX IF NOT EXISTS profiles_created_at_id_desc_idx ON public.profiles (created_at DESC, id DESC);`, matching `DatabaseService.fetchDiscoverProfiles()` `.order('created_at', ascending: false).order('id', ascending: false).range(...)`. |

---

## 3. Confirmed Issues Found During Independent Verification

### `SQL-01` (Medium — Functional): `community_join_requests.status` `CHECK` Constraint Rejects `'cancelled'`
- **Files:** `supabase/migrations/202612020004_community_circles_geo_admin.sql:21-22`, `supabase/migrations/202612061001_batch2_authorization_and_discover_pagination.sql:46`
- **Details:** `community_join_requests` has `CHECK (status IN ('pending', 'accepted', 'rejected'))`. `community_join_requests_applicant_cancel` allows applicants to `UPDATE` their pending application to `status = 'cancelled'`, which will fail at runtime with PostgreSQL error `23514` (`check_violation`) unless the `CHECK` constraint is altered to include `'cancelled'` (or applicants cancel via `DELETE`).
- **Impact:** Security is **not** weakened (self-approval remains impossible), but applicant cancellation via `UPDATE` will fail until the `CHECK` constraint is updated.

### `SQL-02` (High — Test Script Bug): `supabase/tests/batch2_authorization.test.sql` Fails Setup on Real PostgreSQL
- **File:** `supabase/tests/batch2_authorization.test.sql`
- **Confirmed Schema Mismatches:**
  1. **Non-existent `active` column & wrong `ON CONFLICT` target on `explore_user_controls` (lines 25–27):** `20261205161600:1-9` defines `(user_id, target_user_id, control)` with `PRIMARY KEY (user_id, target_user_id, control)` and **no `active` column**.
  2. **Invalid UUID `'circle-test-1'` & missing `communities` parent row (lines 30–32, 39–69):** `community_join_requests.community_id` (`202612020004:17`) is `uuid NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE`. `'circle-test-1'` will fail with `22P02` (`invalid input syntax for type uuid`) and FK violation `23503`.
  3. **Missing `CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;` & `auth.users` required columns (lines 1–10):** Unlike `chat_authorization.test.sql:3-29`, `batch2_authorization.test.sql` omits `aud`, `role`, `encrypted_password` on `auth.users` and does not ensure `pgtap` is loaded.

---

## 4. Unresolved Risks & Deployment Prerequisites

1. **Duplicate Migration `202612030001` (`P1-10`):** Remote `supabase_migrations.schema_migrations` must be reconciled before running `supabase db push`.
2. **External Database Objects Not in `supabase/migrations/`:** `profiles`, `communities`, `community_members`, `community_posts`, `vyom_reels`, `is_current_member_active()`, and `is_active_discoverable_auth_profile()` exist outside `supabase/migrations/` and require remote/staging verification.
3. **Applicant Cancel `CHECK` Constraint (`SQL-01`):** Decide before deployment whether to add a small follow-up migration updating `community_join_requests_status_check` to include `'cancelled'`.
4. **Test Script Fix (`SQL-02`):** Fix `batch2_authorization.test.sql` before executing pgTAP in staging/CI.

---

## 5. Exact Manual Staging Verification Instructions

Run these steps **only against a disposable/staging database** (never production):

1. **Check remote migration history:**
   ```sql
   SELECT version, name
   FROM supabase_migrations.schema_migrations
   WHERE version LIKE '20261203%' OR version LIKE '20261206%'
   ORDER BY version;
   ```
2. **Reconcile `202612030001` if needed**, then apply `202612061001_batch2_authorization_and_discover_pagination.sql` inside a staging transaction or via `supabase db push` to staging.
3. **Run existing + corrected pgTAP suites in staging:**
   ```bash
   psql "$STAGING_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/chat_authorization.test.sql
   # After fixing SQL-02 in batch2_authorization.test.sql:
   psql "$STAGING_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/batch2_authorization.test.sql
   ```
4. **Verify `EXPLAIN ANALYZE` on Discover pagination:**
   ```sql
   EXPLAIN ANALYZE
   SELECT id, first_name, created_at
   FROM public.discoverable_profiles_v2
   ORDER BY created_at DESC, id DESC
   LIMIT 20 OFFSET 0;
   ```

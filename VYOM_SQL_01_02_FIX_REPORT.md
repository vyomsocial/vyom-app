# VYOM — SQL-01 & SQL-02 Fix Report

**Date:** December 6, 2026  
**Scope:** Strictly limited to **SQL-01** (`community_join_requests` RLS/status consistency) and **SQL-02** (`supabase/tests/batch2_authorization.test.sql` fixture & assertion repair). No Dart/Flutter files were modified, and no migrations were deployed.

---

## 1. Root Cause of Each Issue

### `SQL-01`: `community_join_requests` Status `'cancelled'` Inconsistency
- **Root Cause:** `supabase/migrations/202612020004_community_circles_geo_admin.sql` (`lines 15–26`) defines `community_join_requests.status` with `CHECK (status IN ('pending', 'accepted', 'rejected'))`. Cross-checking all migrations, Edge Functions, and `lib/core/services/database_service.dart` (`lines 3657, 3811, 3849`) confirmed that `'cancelled'` is **not** an intended status in the product schema or Flutter client. `202612061001` had introduced `community_join_requests_applicant_cancel` allowing `UPDATE` to `status = 'cancelled'`, which would fail at runtime with PostgreSQL `23514` (`check_violation`).
- **Resolution:** Instead of introducing an unused `'cancelled'` status into the table `CHECK` constraint, created a new forward-only migration [202612061002_fix_community_join_requests_policies.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612061002_fix_community_join_requests_policies.sql) that drops `community_join_requests_applicant_cancel` and restricts `community_join_requests_admin_update` to `status IN ('pending', 'accepted', 'rejected')` for active `admin`/`owner`/`moderator` members only.

### `SQL-02`: `supabase/tests/batch2_authorization.test.sql` Schema & Fixture Mismatches
- **Root Cause:** The initial pgTAP test script had three schema mismatches against the actual migrations:
  1. Referenced a non-existent `active` column and wrong `ON CONFLICT (user_id, target_user_id)` target on `public.explore_user_controls` (actual PK: `(user_id, target_user_id, control)` in `20261205161600:1-9`).
  2. Used `'circle-test-1'` (invalid `uuid`) without a parent `public.communities` row (`community_join_requests.community_id` is `uuid NOT NULL REFERENCES public.communities(id)` in `202612020004:17`).
  3. Omitted `CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;` and required `auth.users` columns (`aud`, `role`, `encrypted_password`, etc.).

---

## 2. Files Created & Modified

| File | Action | Purpose |
|---|---|---|
| [202612061002_fix_community_join_requests_policies.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612061002_fix_community_join_requests_policies.sql) | **Created** | Forward-only SQL-01 fix removing `community_join_requests_applicant_cancel` and aligning `community_join_requests_admin_update` with `CHECK (status IN ('pending', 'accepted', 'rejected'))`. |
| [batch2_authorization.test.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/tests/batch2_authorization.test.sql) | **Modified** | Repaired pgTAP extension setup, `auth.users`, `explore_user_controls`, `communities` UUID + `community_members` fixtures, and expanded to 12 assertions. |
| [VYOM_SQL_01_02_FIX_REPORT.md](file:///c:/Users/Administrator/Desktop/Vyom/VYOM_SQL_01_02_FIX_REPORT.md) | **Created** | This fix and verification report. |

---

## 3. Security Behavior Before & After

- **Before (`202612061001`):** Applicants could not self-approve, but an unused `community_join_requests_applicant_cancel` policy attempted to allow `status = 'cancelled'` which contradicted the table's `CHECK` constraint (`'pending'`, `'accepted'`, `'rejected'`).
- **After (`202612061002`):**
  - Applicants can only `INSERT` `pending` applications (`community_join_requests_insert`), and have **zero** `UPDATE` access (`0` rows affected on any applicant `UPDATE` attempt).
  - Only active `admin`/`owner`/`moderator` members in `community_members` can `UPDATE` `community_join_requests` (`USING` and `WITH CHECK` both verify active admin/moderator role and `status IN ('pending', 'accepted', 'rejected')`).
  - Existing rows and statuses are preserved untouched.

---

## 4. Tests Added or Corrected (`batch2_authorization.test.sql` — 12 Assertions)

1. Applicant cannot `INSERT` a pre-accepted join request (`42501`).
2. Applicant can `INSERT` a `pending` join request.
3. Applicant `UPDATE` attempting self-approval returns `0` rows (`is_empty(... RETURNING id)`).
4. Community admin can `UPDATE` join request to `'accepted'`.
5. Blocked user cannot follow blocker in `user_follows` (`42501`).
6. User cannot directly follow a private profile without an accepted `friend_requests` row (`42501`).
7. User can follow a public, non-blocked user.
8. `UPDATE` on `user_follows` is denied (`42501`).
9. `SELECT` on own `user_follows` row succeeds (`count = 1`).
10. `DELETE` on own `user_follows` row succeeds.
11. `vyom_can_message_user_v1` returns `false` for blocked users.
12. `nearby_profiles_v1` excludes both blocked and private users.

---

## 5. Commands Executed & Real Results

| Check | Command | Executed | Result |
|---|---|---|---|
| **Search `community_join_requests` usages** | `Select-String -Path ... -Pattern "community_join_requests"` | Yes | Confirmed `'cancelled'` is not used anywhere in SQL, Edge Functions, or Flutter. |
| **Local PostgreSQL / pgTAP check** | `Get-Command psql, supabase, docker` | Yes (prior step) | Unavailable (exit code 1). |
| **pgTAP execution (`batch2_authorization.test.sql`)** | `supabase test db` / `psql` | **No** | **NOT VERIFIED** — no PostgreSQL/pgTAP or Docker environment on this machine. |
| **Dart format / analyze / Flutter test** | N/A | Not re-run | No Dart files were modified. |

---

## 6. Remaining Limitations & Unverified Items

- **Live pgTAP Execution (`NOT VERIFIED`):** Both `202612061001_batch2_authorization_and_discover_pagination.sql` and `202612061002_fix_community_join_requests_policies.sql`, plus `supabase/tests/batch2_authorization.test.sql`, must be executed against a disposable staging PostgreSQL/Supabase database before production deployment.
- **Staging Prerequisite:** Reconcile the pre-existing `202612030001` duplicate migration prefix (`P1-10`) against `supabase_migrations.schema_migrations` prior to running `supabase db push`.

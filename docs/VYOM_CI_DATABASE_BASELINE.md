# VYOM Isolated CI Database Baseline Plan

**Date:** 2026-12-20  
**Target:** Reproducible isolated `pgtap-sql` CI job (never connected to production `rfqfydxhdubkdyzisgih`)

---

## 1. Swipe & `vyom_swipe_dating.test.sql` Dependency Inventory

### Tables (13)
| Table | Origin | Status in Tracked `supabase/migrations/` |
|---|---|---|
| `auth.users` | Supabase Auth (`gotrue`) | Provided by `supabase start` |
| `public.profiles` | Live-only `20261117105224_20261117_admin_panel` | **Missing `CREATE TABLE`** in repo (only `ALTER TABLE` in `202612050001`+) |
| `public.conversations` | Live-only `20261119000000_live_chat_community` | **Missing `CREATE TABLE`** in repo (only `ALTER TABLE` in `202612050001`+) |
| `public.user_profiles` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.profile_visibility` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.relationship_preferences` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.social_preferences` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.interest_profiles` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.personality_profiles` | `202612020006_onboarding_profile_tables.sql` | Tracked |
| `public.user_entitlements` | `202612071005_batch_e_billing_entitlements.sql` | Tracked |
| `public.friend_requests` | `202612020001_friend_requests_and_connect.sql` | Tracked |
| `public.explore_user_controls` | `20261205161600_p0_chat_block_authorization.sql` | Tracked |
| `public.user_reports` | `202611280004_trust_reporting_contacts.sql` | Tracked |
| `public.vyom_user_locations` | `202605120001_nearby_discovery.sql` | Tracked |

### Functions, Triggers & Extensions
- **Extensions:** `extensions.pgtap` (created in test via `CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions`), `pgcrypto` (`gen_random_uuid()`).
- **Helper Functions (all tracked):** `private.vyom_current_user_is_adult_v1()`, `private.vyom_user_is_adult_v1(uuid)`, `private.vyom_user_age_v1(uuid)`, `private.vyom_users_same_social_bracket_v1(uuid,uuid)`, `public.vyom_pair_is_blocked_v1(uuid)`, `public.vyom_lock_user_pair_v1(uuid,uuid)`, `public.vyom_get_or_create_conversation(uuid)`, `public.is_current_member_active()`.
- **Triggers & Policies:** `vyom_private_dob_adult_guard_v1` / `vyom_guard_private_dob_v1` (bypassed in test via `set_config('vyom.age_review_bypass', 'true', true)`), `vyom_swipe_match_block_guard` on `explore_user_controls`.

---

## 2. Why `supabase start` Alone Fails Today

1. **Fixed:** `supabase/config.toml` was missing — now created with `major_version = 17` matching live PostgreSQL `17.11.0.019`.
2. **Remaining gap:** `supabase/migrations/` is missing the initial `20261117*`–`20261119*` base tables (`public.profiles`, `public.conversations`, `public.communities`, `public.barg_profiles`, `public.admin_users`) and contains 14 superseded/alias local-only files (`20261215040000`, `20261216100000`, etc.) that conflict with newer live-applied migrations.
3. **Local Docker:** Docker is not installed on this Windows workstation, so `supabase start` must run on GitHub Actions (`ubuntu-latest`) or a Docker-enabled host.

---

## 3. Reproducible Read-Only Schema Snapshot Plan (Requires Owner Approval)

To run `pgtap-sql` against an isolated database without fabricating the 58 live-only migrations or copying any production data:

1. **Export schema-only DDL (read-only, zero rows, zero secrets):**
   ```bash
   # Requires direct Postgres connection string or Supabase CLI linked read-only session
   pg_dump "$SUPABASE_DB_URL" \
     --schema-only \
     --schema=public \
     --schema=private \
     --no-owner \
     --no-privileges \
     --exclude-table-data='*' \
     -f supabase/tests/_baseline/000_sanitized_schema.sql
   ```
   - Verify the exported file contains **only** `CREATE TABLE` / `CREATE FUNCTION` / `CREATE POLICY` / `CREATE INDEX` DDL — zero `COPY` / `INSERT` statements, zero user emails, zero tokens, zero secrets.
2. **In CI (`pgtap-sql` job):**
   - Start isolated local Supabase (`supabase start`) with migrations skipped or load `000_sanitized_schema.sql` + pending `20261221120000_vyom_swipe_dating.sql` into the local `127.0.0.1:54322` Postgres container.
   - Execute `supabase test db supabase/tests/vyom_swipe_dating.test.sql` against `127.0.0.1:54322`.
   - Tear down with `supabase stop --no-backup`.
3. **All other CI jobs remain independent:** `flutter`, `admin`, and `edge-and-migrations` do not depend on `pgtap-sql` or production access.

# VYOM Production SQL Review

**Date:** 2026-12-20  
**Target Database:** `rfqfydxhdubkdyzisgih` (`ap-south-1`, PostgreSQL `17.11.0.019`)  
**Scope:** Detailed security, schema, and production compatibility review of the 5 genuine pending local migrations. **Nothing has been deployed.**

---

## Summary Verdicts

| # | Migration File | Verdict | Key Finding |
|---|---|---|---|
| 1 | `20261215020000_admin_ai_provider_config.sql` | **READY FOR DEPLOYMENT** | Additive table (`service_role`-only RLS/grants), idempotent, zero impact on existing data. |
| 2 | `20261218135500_support_admin_mutations_atomic.sql` | **READY FOR DEPLOYMENT** | Additive `service_role` RPCs (`admin_add_support_note_v1`, `admin_update_support_ticket_status_v1`) gated by `admin_has_permission(..., 'support.respond')`. |
| 3 | `20261220120000_google_play_billing.sql` | **BLOCKED** | Fixed `DROP FUNCTION IF EXISTS public.vyom_get_my_entitlement_v1();` (`42P13` return-type change). SQL itself is safe, but blocked by missing `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` & Play Console product setup. |
| 4 | `20261221120000_vyom_swipe_dating.sql` | **BLOCKED** | Fixed teen-chat regression in `vyom_can_message_user_v1` and gated existing-user trial rollout behind `vyom_grant_existing_adult_trials_v1(p_cutoff)`. Blocked until pgTAP (`vyom_swipe_dating.test.sql`) runs in CI/CLI. |
| 5 | `20261221130000_r2_dual_bucket_media_assets.sql` | **READY FOR DEPLOYMENT** | Additive `media_assets.bucket_name` column (`DEFAULT 'vyom'`), preserves all legacy `vyom` / `cdn.mygopal.in` media. |

---

## Detailed Review

### 1. `20261215020000_admin_ai_provider_config.sql` — **READY FOR DEPLOYMENT**
- **Purpose:** Creates `public.admin_ai_provider_config` (`id`, `provider`, `model`, `base_url`, `api_key`, `updated_at`) and seeds default `'active'` row (`gemini` / `gemini-2.0-flash`, empty `api_key`).
- **Live Verification:** `admin_ai_provider_config` does not exist in live DB; `admin_panel/src/app/api/admin/route.ts` queries it on `GET ?action=overview` and `POST ?action=update_ai_config`.
- **Security & RLS:** `ENABLE ROW LEVEL SECURITY`; `REVOKE ALL` from `PUBLIC`, `anon`, `authenticated`; `GRANT ALL` to `service_role` only. Normal authenticated users cannot read or write API keys.
- **Idempotency & Rollback:** Uses `CREATE TABLE IF NOT EXISTS` and `ON CONFLICT (id) DO NOTHING`. Safe rollback: `DROP TABLE IF EXISTS public.admin_ai_provider_config;`.
- **Data Safety:** Zero impact on existing tables or user data.

### 2. `20261218135500_support_admin_mutations_atomic.sql` — **READY FOR DEPLOYMENT**
- **Purpose:** Creates `public.admin_add_support_note_v1(uuid, uuid, text)` and `public.admin_update_support_ticket_status_v1(uuid, uuid, text)` used by `admin_panel/src/app/api/admin/route.ts`.
- **Live Verification:** `support_tickets`, `support_ticket_messages`, `support_ticket_events`, and `admin_has_permission(uuid, text)` all exist live with matching columns and constraints (`support_tickets_status_check` allows `'open'`, `'in_progress'`, `'waiting_for_user'`, `'resolved'`, `'closed'`).
- **Security & RLS:** Both functions are `SECURITY DEFINER`, `SET search_path = ''`, check `admin_has_permission(p_admin_user_id, 'support.respond')` (raising `42501` if unauthorized), and `REVOKE ALL` from `PUBLIC`, `anon`, `authenticated` with `GRANT EXECUTE` to `service_role` only.
- **Idempotency & Rollback:** `CREATE OR REPLACE FUNCTION` wrapped in `BEGIN ... COMMIT`. Safe rollback: `DROP FUNCTION IF EXISTS` for both signatures.
- **Data Safety:** Additive only; updates only targeted ticket row when called by an authorized admin via Next.js `/api/admin`.

### 3. `20261220120000_google_play_billing.sql` — **BLOCKED** (External Play Console & Secrets)
- **Purpose:** Extends `public.user_entitlements` (`auto_renewing`, `is_active`, `last_verified_at`, `profile_boost_credits`, `call_credits`), creates `public.play_purchase_records`, adds `vyom_record_play_purchase_v1` (`service_role` only), `vyom_consume_billing_credit_v1` (adult-only), and updates `vyom_get_my_entitlement_v1()`.
- **Issue Found & Fixed Locally:** Live `vyom_get_my_entitlement_v1()` returns 5 columns while this migration returns 8 columns. Added `DROP FUNCTION IF EXISTS public.vyom_get_my_entitlement_v1();` before `CREATE OR REPLACE FUNCTION` to prevent PostgreSQL `42P13` ("cannot change return type of existing function").
- **Security & RLS:** `play_purchase_records` has RLS enabled and all privileges revoked from `PUBLIC`/`anon`/`authenticated`. `vyom_record_play_purchase_v1` enforces `auth.role() = 'service_role'` and `private.vyom_user_is_adult_v1(p_user_id)`. Teens always receive `'free'` / `'inactive'` from `vyom_get_my_entitlement_v1()`.
- **Blocker:** `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` secret is missing in Supabase, Play Console products (`vyom_premium`, `vyom_profile_boost`, `vyom_call_credits`) must be verified/activated, and `supabase/tests/google_play_billing.test.sql` has not been run yet.

### 4. `20261221120000_vyom_swipe_dating.sql` — **BLOCKED** (Pending pgTAP Execution in CLI/CI)
- **Purpose:** Adds Swipe tables (`vyom_swipe_actions`, `vyom_swipe_matches`, `vyom_swipe_match_notifications`), `dating_trial_audit_logs`, 7 `vyom_swipe_*` RPCs, notification outbox lease RPCs, and `vyom_grant_existing_adult_trials_v1(p_cutoff)`.
- **Live Dependencies:** All 13 referenced tables and 9 referenced helper functions verified present in live DB.
- **Security & Business Rules Verified in SQL:**
  - **Strict 18+ Adult Mode:** All Swipe RPCs check `private.vyom_current_user_is_adult_v1()` and `is_current_member_active()`.
  - **Teen-to-Teen Chat Preserved:** `vyom_can_message_user_v1` preserves `private.vyom_users_same_social_bracket_v1(v_user_id, p_other_user_id)` while revoking chat if a Swipe match is `unmatched` or `blocked`.
  - **Atomic & Concurrency-Safe Matching:** `vyom_swipe_record_v1` acquires `vyom_lock_user_pair_v1(v_user_id, p_target_id)` and enforces canonical `UNIQUE (user_low, user_high)`.
  - **30-Day Trial Rules:** Signup trial uses `auth.users.created_at + interval '30 days'` (no auto-charge, idempotent, audited in `dating_trial_audit_logs`). Existing-user rollout grant is **not** executed in the migration and is gated behind `service_role`-only `vyom_grant_existing_adult_trials_v1(p_cutoff)`.
- **Note on `user_entitlements_tier_check`:** Defines a superset of tiers (`free`, `premium`, `silver`, `gold`, `velvet_black`, `plus`, `pro`, `elite`), compatible with `20261220120000_google_play_billing.sql`.
- **Blocker:** `supabase/tests/vyom_swipe_dating.test.sql` must be executed via Supabase CLI / pgTAP before deployment.

### 5. `20261221130000_r2_dual_bucket_media_assets.sql` — **READY FOR DEPLOYMENT**
- **Purpose:** Adds `bucket_name text NOT NULL DEFAULT 'vyom'` with `CHECK (bucket_name IN ('vyom', 'vyom-private-media'))` and index `(bucket_name, status)` on `public.media_assets`.
- **Data Safety:** All 15 existing `media_assets` rows and all legacy `cdn.mygopal.in` / `vyom` URLs remain untouched with `bucket_name = 'vyom'`. New uploads via updated `r2-media` target `vyom-private-media` once `R2_PRIVATE_BUCKET_NAME` is configured.
- **Rollback:** `DROP INDEX IF EXISTS public.media_assets_bucket_status_idx; ALTER TABLE public.media_assets DROP COLUMN IF EXISTS bucket_name;`.

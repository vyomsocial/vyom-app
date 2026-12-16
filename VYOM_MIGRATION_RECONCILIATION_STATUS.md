# VYOM — Migration Reconciliation Status (`P1-10`)

**Updated:** December 7, 2026  
**Status:** **BLOCKED (Awaiting Authorized Read-Only Remote Inspection)**

## 1. Conflicting Local Migrations
1. `supabase/migrations/202612030001_chat_partner_profiles_rpc.sql` (lines 1–47)
   - **SQL Purpose:** Creates `public.get_chat_partner_profiles_v1(uuid[])` (`SECURITY DEFINER`, `SET search_path = ''`, grants `EXECUTE` to `authenticated`). Later superseded by `202612030004` and `20261205193000_block_aware_chat_partner_profiles.sql`.
2. `supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql` (lines 1–5)
   - **SQL Purpose:** Runs `ALTER TABLE public.personality_profiles ALTER COLUMN source_answers_hash SET DEFAULT '';`.

## 2. Remote Status & Conflict Analysis
- **Remote Status:** **NOT VERIFIED / BLOCKED.** `supabase` CLI and `psql` are not installed locally, and no remote database credentials are used in this workspace.
- **Conflict:** Both files share version prefix `202612030001`, which `supabase_migrations.schema_migrations` uses as the primary version key. Running `supabase db push` without reconciliation risks skipping one file or failing with a duplicate version key.

## 3. Safe Next Action (Manual Verification Required Before Deployment)
1. Run read-only inspection against the target database:
   ```sql
   SELECT version, name FROM supabase_migrations.schema_migrations WHERE version = '202612030001';
   SELECT column_default FROM information_schema.columns
   WHERE table_schema = 'public' AND table_name = 'personality_profiles' AND column_name = 'source_answers_hash';
   ```
2. Do **not** blindly rename or delete `202612030001_*` until remote `schema_migrations` confirms which filename is recorded.
3. Once confirmed, reconcile with `supabase migration repair` or an idempotent forward migration if `source_answers_hash` still lacks `DEFAULT ''`.

## 4. Explicit Deployment Blockers
- Unreconciled `202612030001` prefix blocks automated `supabase db push`.
- Pending staging pgTAP verification of `202612071006_batch_a_rls_and_storage_remediation.sql` and `batch2_authorization.test.sql` (25 assertions).

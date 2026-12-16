# VYOM — Migration Reconciliation Report

**Audit Date:** December 7, 2026  
**Scope:** `supabase/migrations/` (43 SQL files)

## 1. Duplicate Migration Prefix Conflict (`[P1-10 / MIG-01]`)
- **Conflicting Files (SOURCE VERIFIED):**
  1. `supabase/migrations/202612030001_chat_partner_profiles_rpc.sql` (lines 1–47): Creates `public.get_chat_partner_profiles_v1(uuid[])` (`SECURITY DEFINER`, `SET search_path = ''`).
  2. `supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql` (lines 1–5): Executes `ALTER TABLE public.personality_profiles ALTER COLUMN source_answers_hash SET DEFAULT '';`.
- **Current Status:** **UNRESOLVED.** Inspection of `202612061001` through `202612071005` confirms none of the later migrations rename, consolidate, or re-apply `source_answers_hash` default.
- **Impact:** Supabase CLI tracks `supabase_migrations.schema_migrations` by leading version timestamp (`202612030001`), causing `supabase db push` / `migration up` conflicts or skipped tracking for one of the two files.

## 2. Remote Schema History Verification
- **Status:** **NOT VERIFIED / BLOCKED** (`supabase` CLI and `psql` are not installed locally, and no read-only remote database credentials were used).
- **Required Action Before Release:** Query `SELECT version, name FROM supabase_migrations.schema_migrations WHERE version = '202612030001';` on staging/production, verify whether `personality_profiles.source_answers_hash` has `DEFAULT ''`, and reconcile the duplicate prefix via `supabase migration repair` / re-timestamped idempotent migration without altering remote history destructively.

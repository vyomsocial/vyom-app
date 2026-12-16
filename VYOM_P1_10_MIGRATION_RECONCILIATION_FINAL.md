# VYOM — P1-10 Migration Reconciliation Final Report

**Verification Date:** December 7, 2026  
**Finding ID:** `P1-10`  
**Severity:** P1  
**Status:** **BLOCKED BY ENVIRONMENT**  
**Release Impact:** **BLOCKER** for automated `supabase db push` until remote `schema_migrations` is inspected.

## 1. Duplicate Prefix Files
1. `supabase/migrations/202612030001_chat_partner_profiles_rpc.sql` — Creates `public.get_chat_partner_profiles_v1(uuid[])` (`SECURITY DEFINER`, `SET search_path = ''`; later superseded by `202612030004` and `20261205193000`).
2. `supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql` — Runs `ALTER TABLE public.personality_profiles ALTER COLUMN source_answers_hash SET DEFAULT '';`.

## 2. Later Migrations Inspected (`202612061001`–`202612071007`)
- Ordering from `202612061001` through `202612071007` is unique and sequential; none modify `personality_profiles.source_answers_hash`.

## 3. Required Read-Only Staging/Production Operator Query
```sql
SELECT version, name
FROM supabase_migrations.schema_migrations
WHERE version = '202612030001';

SELECT column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'personality_profiles'
  AND column_name = 'source_answers_hash';
```
- **Prohibition:** Do not blindly rename, delete, or replay either file before running the query above on the target Supabase project.

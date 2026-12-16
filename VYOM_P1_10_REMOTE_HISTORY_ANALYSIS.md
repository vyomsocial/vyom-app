# VYOM — P1-10 Remote History Analysis

**Status:** **PENDING USER INPUT** (Supabase Dashboard SQL Editor access is manual; no CLI/browser database connection is available from this workspace.)

## 1. Read-Only Queries to Execute in Supabase Dashboard SQL Editor

Please run these **read-only** queries in your **staging** (and target) Supabase Dashboard SQL Editor and paste the exact output here:

### Query 1 — Inspect `supabase_migrations.schema_migrations` Structure
```sql
SELECT
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'supabase_migrations'
  AND table_name = 'schema_migrations'
ORDER BY ordinal_position;
```

### Query 2 — Inspect Duplicate Timestamp `202612030001`
```sql
SELECT *
FROM supabase_migrations.schema_migrations
WHERE version = '202612030001';
```

### Query 3 — Inspect Nearby Migration History
```sql
SELECT *
FROM supabase_migrations.schema_migrations
WHERE version >= '202612020000'
  AND version <= '202612040000'
ORDER BY version;
```

### Query 4 — Inspect Actual Schema Effects of Both Migrations (Read-Only)
```sql
SELECT column_name, column_default, is_nullable, data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'personality_profiles'
  AND column_name = 'source_answers_hash';

SELECT p.proname, pg_get_function_result(p.oid) AS result_type
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname = 'get_chat_partner_profiles_v1';
```

## 2. Recorded Remote Results
- **Pending User Input:** Awaiting pasted query outputs from the user.

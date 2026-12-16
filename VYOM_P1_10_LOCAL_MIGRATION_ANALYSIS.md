# VYOM — P1-10 Local Migration Analysis

**Inspection Date:** December 7, 2026  
**Prefix Investigated:** `202612030001`  

## 1. Duplicate Files in `supabase/migrations/`
| Item | Migration A | Migration B |
|---|---|---|
| **Exact Filename** | `202612030001_chat_partner_profiles_rpc.sql` | `202612030001_fix_personality_source_answers_hash_default.sql` |
| **File Size** | `1,229` bytes | `212` bytes |
| **Last Modified** | `2026-12-03 01:03:08` | `2026-12-03 10:14:06` |
| **SQL Objects Created/Altered** | `CREATE OR REPLACE FUNCTION public.get_chat_partner_profiles_v1(uuid[])` (`SECURITY DEFINER`, `SET search_path = ''`), `REVOKE ALL`, `GRANT EXECUTE TO authenticated` | `ALTER TABLE public.personality_profiles ALTER COLUMN source_answers_hash SET DEFAULT '';` |
| **Policies / Triggers** | None | None |
| **Earlier Dependencies** | `public.profiles`, `public.conversations` (`20261130054900_realtime_chat.sql`) | `public.personality_profiles` with legacy `source_answers_hash` column |
| **Later Dependencies** | Superseded by `202612030003` (lines 82–127), `202612030004` (lines 71–118), `20261205193000` (lines 4–54); tested in `chat_authorization.test.sql` (lines 666, 851, 961); called in `lib/core/services/database_service.dart:3278` | None in later migrations (`202612030002`–`202612071007`) |

## 2. Complete SQL Contents
### `202612030001_chat_partner_profiles_rpc.sql`
```sql
CREATE OR REPLACE FUNCTION public.get_chat_partner_profiles_v1(
  p_partner_ids uuid[]
)
RETURNS TABLE(
  id uuid, first_name text, full_name text, age int,
  avatar_url text, avatar_urls text[], last_active_at timestamptz,
  is_verified boolean, compatibility_score numeric
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$ ... $$;
REVOKE ALL ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) TO authenticated;
NOTIFY pgrst, 'reload schema';
```

### `202612030001_fix_personality_source_answers_hash_default.sql`
```sql
ALTER TABLE public.personality_profiles
  ALTER COLUMN source_answers_hash SET DEFAULT '';
NOTIFY pgrst, 'reload schema';
```

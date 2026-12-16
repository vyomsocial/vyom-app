# VYOM — P1-10 Dependency and Schema Comparison

**Status:** **INCONCLUSIVE — REMOTE SCHEMA EVIDENCE REQUIRED**

## 1. Local vs. Remote Comparison Table
| Item | Local Migration A | Local Migration B |
|---|---|---|
| **Filename** | `202612030001_chat_partner_profiles_rpc.sql` | `202612030001_fix_personality_source_answers_hash_default.sql` |
| **Timestamp** | `202612030001` | `202612030001` |
| **SQL Purpose** | Create `get_chat_partner_profiles_v1(uuid[])` | Set `DEFAULT ''` on `personality_profiles.source_answers_hash` |
| **Objects Affected** | `public.get_chat_partner_profiles_v1(uuid[])` | `public.personality_profiles.source_answers_hash` |
| **Policies Affected** | None | None |
| **Functions Affected** | `public.get_chat_partner_profiles_v1(uuid[])` | None |
| **Dependencies** | `20261130054900` -> superseded by `202612030003`, `202612030004`, `20261205193000` | `personality_profiles` (`202612020006` / legacy column) |
| **Remote History Evidence** | **PENDING USER INPUT** | **PENDING USER INPUT** |
| **Remote Schema Evidence** | **PENDING USER INPUT** | **PENDING USER INPUT** |
| **Risk** | Low if `202612030003`/`0004`/`20261205193000` already applied (`DROP FUNCTION IF EXISTS` + `CREATE OR REPLACE`) | **Medium/High**: If `202612030001` was recorded for Migration A only, `source_answers_hash` may still lack `DEFAULT ''`, breaking onboarding upserts; replaying `202612030001` fails CLI tracking |

## 2. Dependency & Regression Risks
- **Migration Replay Failure:** Supabase CLI keys `schema_migrations` by `version` (`202612030001`). Two files with the same prefix cause `supabase db push` / `migration up` conflicts.
- **Function Signature Risk:** `202612030003` and `202612030004` safely run `DROP FUNCTION IF EXISTS public.get_chat_partner_profiles_v1(uuid[])` before recreating with `is_official` / `is_premium`.
- **Missing Default Risk:** If `source_answers_hash` lacks `DEFAULT ''` remotely, `personality_profiles` inserts without `source_answers_hash` can fail `NOT NULL` constraints.

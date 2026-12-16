# VYOM — P1-10 Safe Reconciliation Proposal

**Status:** **PROPOSED — DO NOT IMPLEMENT UNTIL REMOTE QUERY RESULTS & USER APPROVAL ARE RECEIVED**

## 1. Candidate Safe Approaches (Pending Remote Query Results)
- **Case A (Both `get_chat_partner_profiles_v1` and `DEFAULT ''` are already present remotely, and `202612030001` is recorded):**
  - Keep remote `schema_migrations` untouched, and only after user confirmation, determine whether a non-destructive local history alignment or forward-only idempotent migration is needed for fresh environments.
- **Case B (`202612030001` is recorded for `chat_partner_profiles_rpc`, and `source_answers_hash` still lacks `DEFAULT ''`):**
  - Keep `202612030001` history untouched; add a **new forward-only idempotent migration** (e.g., `202612071008_...`) that safely sets `DEFAULT ''` on `personality_profiles.source_answers_hash` if the column exists, without modifying remote `schema_migrations`.
- **Case C (Neither is recorded remotely):**
  - Re-timestamp the uncommitted/unapplied local migration to a unique timestamp before running `supabase db push` on staging.

## 2. Safety & Rollback Analysis
- **No Remote History Mutation:** Never manually `DELETE` or `UPDATE` `supabase_migrations.schema_migrations` without DBA review.
- **No Data Loss:** `ALTER COLUMN ... SET DEFAULT ''` is metadata-only and reversible (`DROP DEFAULT`).
- **Remaining Uncertainty:** Exact `schema_migrations` row(s) and `personality_profiles.source_answers_hash` default in the user's Supabase project.

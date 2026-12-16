# VYOM — Supabase & Database Re-Audit Report

**Audit Date:** December 7, 2026  
**Scope:** 38 SQL migrations (`supabase/migrations/`), 2 pgTAP test suites (`supabase/tests/`).  
**Runtime Status:** **NOT VERIFIED** (`psql`, `supabase`, `docker` unavailable locally).

---

## 1. Independent Verification of Batch 2 & SQL-01/SQL-02

1. **`202612061001_batch2_authorization_and_discover_pagination.sql`:**
   - `community_join_requests_insert`: Enforces `status = 'pending'` (`P1-05` fixed in SQL).
   - `user_follows`: Revokes `UPDATE` from `authenticated`, drops `user_follows_update_own`, and enforces block + private-profile checks on `INSERT` (`P1-06` fixed in SQL).
   - `vyom_can_message_user_v1(uuid)`: `STABLE SECURITY DEFINER SET search_path = ''`, advisory locks removed from read path; `vyom_get_or_create_conversation(uuid)` retains `vyom_lock_user_pair_v1` (`P1-08` fixed in SQL).
   - `nearby_profiles_v1`, `nearby_community_posts_v1`, `nearby_vyom_reels_v1`: Require `auth.uid() IS NOT NULL` and exclude bidirectional blocks; `nearby_profiles_v1` enforces `is_current_member_active()`, `age >= 18`, `is_private = false`, `profile_visibility.discoverability` (`P1-07` fixed in SQL).
   - `discoverable_profiles_v2`: Adds bidirectional block check (`P2-01` partially fixed; `security_invoker = true` still omitted).
   - `profiles_created_at_id_desc_idx`: Supports deterministic Discover pagination (`P0-02` fixed in SQL).
2. **`202612061002_fix_community_join_requests_policies.sql` (`SQL-01`):**
   - Verified `202612020004:21-22` restricts `status` to `('pending', 'accepted', 'rejected')` and Flutter never uses `'cancelled'`. Drops unused `community_join_requests_applicant_cancel` and restricts `community_join_requests_admin_update` to active `admin`/`owner`/`moderator` members with `status IN ('pending', 'accepted', 'rejected')`.
3. **`supabase/tests/batch2_authorization.test.sql` (`SQL-02`):**
   - Verified all 12 pgTAP assertions, `pgtap` extension load, `auth.users` columns, `explore_user_controls` PK `(user_id, target_user_id, control)`, valid UUID `communities` fixture, and `BEGIN; ... ROLLBACK;` isolation.

---

## 2. Remaining Database & Migration Risks
- **`P1-10`:** Duplicate migration prefix `202612030001` (`chat_partner_profiles_rpc.sql` & `fix_personality_source_answers_hash_default.sql`) requires remote `schema_migrations` reconciliation.
- **`P1-16`:** `vyom_start_call_v1` (`20261205161600:739-831`) still lacks `pg_advisory_xact_lock`.
- **`P2-02`, `P2-03`, `P2-13`, `P3-01`, `P3-02`:** Chat deletion/auto-delete block checks, `calls_read_participant` block check, `apply_to_community_v1` client-supplied geo, `vyom_private_profile_media_objects` cascade FK, and `vyom_haversine_km` `search_path`.
- **Missing Base `CREATE TABLE` Migrations:** Core tables (`profiles`, `conversations`, `messages`, `communities`, `vyom_reels`, etc.) exist outside `supabase/migrations/` and require remote DB verification.

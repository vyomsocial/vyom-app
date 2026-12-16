# VYOM — Database, RLS, Storage & Edge Function Verification

**Verification Date:** December 6, 2026  
**Scope:** 38 SQL migrations (`supabase/migrations/`), 2 pgTAP test suites (`supabase/tests/`), 4 Edge Functions (`supabase/functions/`), Storage policies.  
**Runtime Execution Status:** **NOT VERIFIED** (`psql`, `supabase`, `docker`, and `deno` are not installed on this Windows host).

---

## 1. Critical Review: `SQL-01` & `SQL-02`

### `SQL-01` (`202612061002_fix_community_join_requests_policies.sql`)
- **Verified Product Logic:** `202612020004_community_circles_geo_admin.sql:21-22` defines `CHECK (status IN ('pending', 'accepted', 'rejected'))`. Cross-checking all migrations, Edge Functions, and `lib/core/services/database_service.dart:3657,3811,3849` confirms `'cancelled'` is not used anywhere.
- **Policy Verification:**
  - `community_join_requests_insert` (`202612061001:7-30`): Enforces `status = 'pending'` for both `application` and `invitation` inserts.
  - `community_join_requests_applicant_cancel`: Dropped by `202612061002:6-7`, removing all direct `UPDATE` access for applicants.
  - `community_join_requests_admin_update` (`202612061002:9-33`): Both `USING` and `WITH CHECK` require active `admin`, `owner`, or `moderator` membership in `public.community_members` and `status IN ('pending', 'accepted', 'rejected')`.
  - **Result:** Applicants cannot self-approve, self-reject, or mutate another user's request; inactive moderators and regular members are blocked; legitimate admin/moderator review actions remain intact.

### `SQL-02` (`supabase/tests/batch2_authorization.test.sql` — 12 Assertions)
1. **Extension & Fixtures:** Loads `pgtap` (`extensions` schema), inserts valid `auth.users` rows (`aud`, `role`, `encrypted_password`, timestamps), `public.profiles`, `public.explore_user_controls` (`(user_id, target_user_id, control)` matching `20261205161600:1-9`), `public.communities` (`uuid`), and `public.community_members`. Wrapped in `BEGIN; ... ROLLBACK;`.
2. **Assertions Verified Against Schema:**
   - **#1 (`throws_ok` `42501`):** Applicant `INSERT` with `status = 'accepted'` fails `community_join_requests_insert`.
   - **#2 (`lives_ok`):** Applicant `INSERT` with `status = 'pending'` succeeds.
   - **#3 (`is_empty` `RETURNING id`):** Applicant `UPDATE` attempting self-approval matches 0 rows under `USING` of `community_join_requests_admin_update`.
   - **#4 (`lives_ok`):** Active circle admin `UPDATE` to `status = 'accepted'` succeeds.
   - **#5 (`throws_ok` `42501`):** Blocked user `INSERT` into `user_follows` fails.
   - **#6 (`throws_ok` `42501`):** Direct `INSERT` into `user_follows` targeting a private profile without accepted `friend_requests` fails.
   - **#7 (`lives_ok`):** `INSERT` into `user_follows` targeting a public, non-blocked user succeeds.
   - **#8 (`throws_ok` `42501`):** `UPDATE` on `user_follows` fails (`REVOKE UPDATE`).
   - **#9 (`is(..., 1)`):** `SELECT` own follow row succeeds (`user_follows_read_own_relations`).
   - **#10 (`lives_ok`):** `DELETE` own follow row succeeds (`user_follows_delete_own`).
   - **#11 (`is(..., false)`):** `vyom_can_message_user_v1` returns `false` for blocked pair.
   - **#12 (`is(..., 0)`):** `nearby_profiles_v1` excludes blocked and private profiles.

---

## 2. RLS, `SECURITY DEFINER`, Storage & Edge Function Status

### Fixed in Batch 2 (`202612061001` + `202612061002`)
- `P0-01`, `P1-05` (`community_join_requests` self-approval & status forgery) — **Fixed in SQL**.
- `P1-06` (`user_follows` `UPDATE` & block/private-profile bypass) — **Fixed in SQL**.
- `P1-07` (`nearby_profiles_v1`, `nearby_community_posts_v1`, `nearby_vyom_reels_v1` missing auth/block/privacy filters) — **Fixed in SQL**.
- `P1-08` (advisory locks inside `SELECT`-path `vyom_can_message_user_v1`) — **Fixed in SQL**; `vyom_get_or_create_conversation` retains `vyom_lock_user_pair_v1`.
- `P0-02` (`profiles_created_at_id_desc_idx` + `fetchDiscoverProfiles` `.range()`) — **Fixed in SQL & Dart**.

### Remaining Database / Storage / Edge Function Issues
- **P1-09:** `vyom_photos_media_delete_guard_v1` (`202612060001:825-837`) blocks owners from deleting legacy private profile photos in `photos`.
- **P1-10:** Duplicate migration prefix `202612030001` (`202612030001_chat_partner_profiles_rpc.sql` and `202612030001_fix_personality_source_answers_hash_default.sql`) requires remote `schema_migrations` reconciliation.
- **P1-16:** `vyom_start_call_v1` (`20261205161600:739-831`) omitted `pg_advisory_xact_lock`.
- **P1-17:** `vyom_register_call_push_token_v1` (`202612050003:224-235`) blocks new user on same device if prior user logged out offline.
- **P2-01 (Partial):** `discoverable_profiles_v2` has block filtering in `202612061001`, but still omits `WITH (security_invoker = true)`.
- **P2-02, P2-03, P2-04, P2-05, P2-06, P2-13, P2-14, P2-15, P2-16, P3-01, P3-02, P3-06:** Documented in `VYOM_COMPLETE_PRODUCTION_AUDIT.md` and `VYOM_MASTER_SECURITY_AUDIT.md`.
- **Unverified Remote Objects:** Tables/functions created outside `supabase/migrations/` (`profiles`, `conversations`, `messages`, `communities`, `vyom_reels`, `is_current_member_active()`, `is_active_discoverable_auth_profile()`, `is_community_member()`, `admin_has_permission()`).

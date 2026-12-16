# VYOM — Database RLS & Storage Security Audit

**Audit Date:** December 7, 2026  
**Scope:** `supabase/migrations/` (43 files), `supabase/tests/` (2 pgTAP files), and `lib/core/services/storage_media_service.dart`.  
**Runtime Status:** `psql` / `supabase` / `docker` are unavailable locally; all SQL findings are **SOURCE VERIFIED** and **NOT VERIFIED** at database runtime.

## 1. Previously Fixed RLS Issues (Verified in Source)
- **`P0-01`, `P1-05`, `SQL-01`, `SQL-02` (Community Join Requests):** Fixed in `202612061001_batch2_authorization_and_discover_pagination.sql:5-77` and `202612061002_fix_community_join_requests_policies.sql:6-35`. `INSERT` enforces `status = 'pending'`; `UPDATE` restricts to active `community_members` (`admin`/`owner`/`moderator`) with `status IN ('pending', 'accepted', 'rejected')`.
- **`P1-06` (User Follows):** Fixed in `202612061001:69-133` (`REVOKE UPDATE` + block/private-profile checks on `INSERT`).
- **`P1-07` (Nearby RPCs):** Fixed in `202612061001:207-395` (auth, `is_current_member_active()`, blocks, privacy, `age >= 18`).
- **`P1-08` (Messaging Read Locks):** Fixed in `202612061001:119-203` (removed `vyom_lock_user_pair_v1` from `SELECT` RLS path).
- **`discoverable_profiles_v2` `security_invoker`:** Fixed in `202612071001_batch_a_storage_rls_and_security.sql:81-82`.

## 2. Open Database & Storage RLS Findings
- **[P1-09 / RLS-01] P1 — `photos` Bucket Lacks Permissive `FOR DELETE` Policy in Migrations (SOURCE VERIFIED):**
  - `202612071001_batch_a_storage_rls_and_security.sql:6-18` recreates `vyom_photos_media_delete_guard_v1` (`AS RESTRICTIVE FOR DELETE TO authenticated`), allowing owners to pass the restrictive guard. However, `vyom_private_media_delete_v1` (`202612060001:790-802`) only covers `private-profile-media`, `avatars`, and `profile-photos`. Without a separate `PERMISSIVE` `FOR DELETE` policy on `bucket_id = 'photos'`, PostgreSQL RLS denies all deletes on `photos`.
- **[RLS-02] P1 — `community_messages` Policies Omit `status = 'active'` Check (SOURCE VERIFIED):**
  - `202612071003_batch_c_social_features.sql:76-111` (`community_messages_select_member`, `community_messages_insert_member`) check `EXISTS (SELECT 1 FROM public.community_members cm WHERE cm.community_id = community_messages.community_id AND cm.user_id = auth.uid())` without `AND cm.status = 'active'`.
- **[RLS-03] P1 — `stories` SELECT Policy Omits Private/Suspended/Incognito Author Checks (SOURCE VERIFIED):**
  - `202612071003_batch_c_social_features.sql:26-41` (`stories_select_active`) checks `is_current_member_active()`, `expires_at > now()`, and `explore_user_controls` blocks, but does not filter out `is_private`, `is_suspended`, or `is_incognito` authors.
- **[RLS-04] P1 — `chat-media` Storage SELECT Omits Block Checks (SOURCE VERIFIED):**
  - `202612071003_batch_c_social_features.sql:155-168` (`vyom_chat_media_select_v1`) checks conversation membership without `vyom_can_message_user_v1(...)`.
- **[STOR-01] P2 — Orphan Cleanup & `chat-media` Owner Parsing Gaps (SOURCE VERIFIED):**
  - `supabase/functions/delete-account/account_deletion.ts:124-139` omits legacy `profile-photos/chat/chat_<uid>_*` paths. `StorageMediaService._ownerId` (`lib/core/services/storage_media_service.dart:138-151`) lacks a branch for `chat-media/chat/<convId>/<uid>/...`.
- **[TEST-01] P2 — pgTAP Suites Do Not Cover Batch A–E or `202612061002` (SOURCE VERIFIED):**
  - `batch2_authorization.test.sql` (12 assertions) and `chat_authorization.test.sql` (87 assertions) lack coverage for `202612061002` and `202612071001`–`202612071005`.

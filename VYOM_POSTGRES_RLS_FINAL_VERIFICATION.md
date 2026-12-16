# VYOM — PostgreSQL & RLS Final Verification

**Verification Date:** December 7, 2026  
**Status:** **BLOCKED BY ENVIRONMENT** (`psql`, `supabase`, and `docker` are not installed locally)  
**Source Status:** **FIXED IN SOURCE — RUNTIME NOT VERIFIED**

## 1. Ready pgTAP Test Suites (`112` Total Assertions)
1. `supabase/tests/chat_authorization.test.sql` — **87 assertions** (covering `realtime.messages`, `verification-docs`, `private-profile-media`, `photos`, `friend_requests`, `conversations`/`messages` block hiding, `set_conversation_auto_delete_v1`).
2. `supabase/tests/batch2_authorization.test.sql` — **25 assertions** (covering `community_join_requests`, `user_follows`, `vyom_can_message_user_v1`, `nearby_profiles_v1`, `P1-09` `photos` DELETE, `RLS-02` `community_messages` active status, `RLS-03` `stories` privacy/suspension/blocked/expired, `RLS-04` `chat-media` SELECT block enforcement).

## 2. Staging Execution Procedure (Operator)
1. Confirm target project ref is **staging** (never production).
2. Reconcile `202612030001` (`VYOM_P1_10_MIGRATION_RECONCILIATION_FINAL.md`).
3. Apply pending migrations (`202612061001`–`202612071007`) to staging.
4. Execute both pgTAP suites (each wrapped in `BEGIN; ... ROLLBACK;`):
   ```bash
   psql "$STAGING_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/chat_authorization.test.sql
   psql "$STAGING_DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/batch2_authorization.test.sql
   ```
5. Verify `0` failed assertions across all `112` tests.

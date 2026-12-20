# VYOM Security Review

**Date:** 2026-12-20  
**Target:** Flutter Android App, Supabase PostgreSQL (`rfqfydxhdubkdyzisgih`), Edge Functions, Cloudflare R2, Admin Panel

## 1. Verified Security Controls

1. **Admin Gate (`vyom_is_admin_v1`):**
   - Verified in live DB: requires `auth.role() = 'service_role'` OR membership in `admin_users` joined with `admin_role_assignments` where `role IN ('SUPER_ADMIN', 'ADMIN')`. Does not trust client metadata.
2. **Admin Age Review (`admin_review_age_restriction_v1`):**
   - Verified in live DB: checks `auth.uid() IS NOT NULL` and `admin_has_permission(auth.uid(), 'members.manage')`. Rejects invalid actions/reasons with `22023`.
3. **Profile Completion (`calculate_profile_completion_v1`):**
   - Verified in live DB: allows only owner (`auth.uid() = p_user_id`), `service_role`, or `vyom_is_admin_v1()`; unauthorized cross-user calls raise `42501`.
4. **Compatibility View (`public.conversation_participants`):**
   - Verified in live DB: `WITH (security_invoker = true)`, `REVOKE ALL` from `PUBLIC` and `anon`, `GRANT SELECT` only to `authenticated` and `service_role`.
5. **Age Eligibility & Teen Safeguards:**
   - `verify_my_dob_v2` enforces under-12 block, 12-17 Teen Mode with guardian email validation, and 18+ Adult Mode server-side.
   - `verify_my_adult_dob_v1` delegates adults to `verify_my_dob_v2` and rejects 12-17 with `22023` guidance instead of marking them age-restricted.
   - Fixed local regression in `20261221120000_vyom_swipe_dating.sql` where `vyom_can_message_user_v1` would have overwritten `vyom_users_same_social_bracket_v1` and broken teen-to-teen chat.
6. **Edge Functions Fail-Closed Behavior:**
   - `call-turn-credentials` and `send-incoming-call-notification` fail closed on rate-limit RPC errors.
   - `ai-wingman` and `AiService` no longer return canned success fallbacks on provider or consent failure.
   - `identity-verification` v7 fails closed with 503 (`provider_not_configured`) when no face verification provider is configured.
7. **R2 Media Authorization:**
   - `r2-media` validates JWT, purpose allowlist, MIME type, byte size, magic-byte file signature (`inspectR2Object`), and RLS read authorization (`vyom_can_read_media_asset_v1`, `vyom_can_read_voice_intro_v1`, `vyom_can_read_community_post_media_v1`) before issuing 60-second presigned GET URLs.
   - Dual-bucket update isolates new private uploads in `vyom-private-media` while preserving `vyom` (`cdn.mygopal.in`).

## 2. Remaining Security / Hygiene Findings

1. **Admin Panel `update_user_flag` (`admin_panel/src/app/api/admin/route.ts:274-291`):**
   - Uses `requireAdmin(req)` (`SUPER_ADMIN` / `ADMIN` only), but writes directly to `profiles` via `service_role` instead of calling `admin_set_member_verification` / `admin_set_member_premium` / `admin_set_member_suspension` RPCs which record `admin_audit_logs`. Recommended to route through those RPCs in a follow-up.
2. **Supabase Security & Performance Linter Warnings (Not Bulk-Modified):**
   - Previously reported warnings (100 `SECURITY DEFINER` functions, 68 RLS initplan warnings, 72 multiple permissive policy warnings, leaked password protection disabled) require per-function/per-policy review and Supabase Auth dashboard configuration (leaked password protection toggle). No blind `REVOKE` or bulk RLS rewrites were executed.
3. **Secrets & Keystore Hygiene:**
   - No secrets, tokens, keystore passwords, or service-account JSON were printed or committed.

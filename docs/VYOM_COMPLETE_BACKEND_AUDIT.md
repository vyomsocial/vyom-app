# VYOM Complete Backend Audit

**Audit date:** 2026-12-20  
**Repository branch:** `fix/notification-and-support-routing`  
**Supabase project:** `rfqfydxhdubkdyzisgih` (`ap-south-1`, PostgreSQL `17.11.0.019`)  
**Cloudflare account:** `60994ea79c30ce9addd2f207b0f441d6` (Public bucket: `vyom`, CDN: `https://cdn.mygopal.in`, Private bucket: `vyom-private-media`)

## 1. Live Database State Summary

- **Public tables:** 110
- **Public views:** 4 (`conversation_participants`, `discoverable_profiles`, `discoverable_profiles_v2`, `explore_community_posts_v1`)
- **Live migration ledger:** 145 entries (latest `20261220120703_align_admin_gate_with_role_assignments`)
- **Local `supabase/migrations/`:** 106 files after adding the 8 `20261220*` production mirror files and `20261221130000_r2_dual_bucket_media_assets.sql`
- **Live row counts observed:**
  - `profiles`: 24
  - `calls`: 11
  - `call_push_tokens`: 0
  - `turn_credential_cache`: 0
  - `media_assets`: 15
  - `user_entitlements`: 0
  - `support_tickets`: 0
  - `guardian_consent_challenges`: 0
  - `admin_users`: 1

## 2. Production Backend Fixes Verified Live & Mirrored Locally

All four Section 4 production fixes were verified directly against `pg_proc`, `pg_views`, and `pg_constraint` on `rfqfydxhdubkdyzisgih` and mirrored locally in `supabase/migrations/`:

| Item | Live Status | Local Mirror Migration | Verdict |
|---|---|---|---|
| `calculate_profile_completion_v1` | Owner, `service_role`, or `vyom_is_admin_v1()`; else SQLSTATE `42501` | `20261220120249_restrict_profile_completion_to_owner_or_admin.sql` | DEPLOYED AND VERIFIED |
| `admin_review_age_restriction_v1` | Verifies `auth.uid()` + `admin_has_permission(auth.uid(), 'members.manage')`; rejects invalid actions (`22023`) | `20261220120638_fix_admin_age_review_permission_check.sql` | DEPLOYED AND VERIFIED |
| `vyom_is_admin_v1` | Checks `service_role` or `admin_users` joined with `admin_role_assignments` (`SUPER_ADMIN`, `ADMIN`) | `20261220120703_align_admin_gate_with_role_assignments.sql` | DEPLOYED AND VERIFIED |
| `public.conversation_participants` | `security_invoker = true` view over `conversations`; `GRANT SELECT` to `authenticated`, `service_role` | `20261220092141_vyom_conversation_participants_compat_view.sql` & `20261220092159_lock_down_conversation_participants_compat_view.sql` | DEPLOYED AND VERIFIED |
| `user_notifications_event_type_check` | Includes `'support_reply'` | `20261220093016_allow_support_reply_notification_event_type.sql` | DEPLOYED AND VERIFIED |
| `admin_audit_logs_action_check` | Includes `'support_ticket_replied'` | `20261220093027_allow_support_ticket_reply_audit_action.sql` | DEPLOYED AND VERIFIED |
| `verify_my_adult_dob_v1` & `parental_consent_status` | Delegates adults to `verify_my_dob_v2`; rejects 12-17 with `22023` guidance; allows `'revoked'` status | `20261220030717_align_legacy_dob_rpc_and_guardian_revocation_status.sql` | DEPLOYED AND VERIFIED |

## 3. Edge Functions Inventory (Live vs Local)

| Slug | Live Version | `verify_jwt` | Local Source Status | Notes |
|---|---|---|---|---|
| `r2-media` | v26 | `true` | Updated locally for dual-bucket (`vyom` + `vyom-private-media`) | Preserves v26 `delete-keys` registry cleanup; requires `20261221130000_r2_dual_bucket_media_assets.sql` + `R2_PRIVATE_BUCKET_NAME` secret before deploy |
| `guardian-consent` | v2 | `false` | Present locally | Missing live secrets: `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, `GUARDIAN_CONSENT_APP_URL` |
| `verify-play-purchase` | v4 | `true` | Updated locally for `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits` | Live v4 uses legacy `vyom_silver_monthly` / `vyom_gold_monthly` / `vyom_velvet_black_monthly`; missing `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` secret and `20261220120000_google_play_billing.sql` |
| `google-play-rtdn` | Not deployed | — | Present locally | Requires `20261220120000_google_play_billing.sql` and Play Console RTDN configuration |
| `call-turn-credentials` | v4 | `true` | Updated locally (fail-closed rate limit) | `METERED_APP_DOMAIN`, `METERED_SECRET_KEY` present in live secrets; `turn_credential_cache` has 0 rows |
| `send-incoming-call-notification` | v4 | `true` | Updated locally (fail-closed rate limit) | `FIREBASE_SERVICE_ACCOUNT_JSON` present in live secrets; `call_push_tokens` has 0 rows |
| `ai-wingman` | v8 | `true` | Updated locally (no canned fallback) | `GEMINI_API_KEY` present in live secrets |
| `delete-account` | v10 | `true` | Present locally | Calls `r2-media` `delete-user` + cleans Supabase Storage & auth user |
| `export-account-data` | v8 | `true` | Mirrored locally from live bundle | Exports `auth_user`, `profile`, `community_posts`, `date_journals`, `secret_crushes`, `swipes`, `messages`, `travel_wishlists`, `trusted_contacts`, `user_reports`, `onboarding_progress`, `user_media_metadata` |
| `identity-verification` | v7 | `true` | Mirrored locally from live bundle | Fail-closed (`provider_not_configured` / 503) until a real verification provider is configured |
| `send-swipe-match-notification` | Not deployed | — | Present locally | Requires `20261221120000_vyom_swipe_dating.sql` |

## 4. Key Fixes Applied in This Session

1. **Production migration mirrors (`supabase/migrations/20261220*`)**: Created 8 local migration files matching the exact live SQL statements on `rfqfydxhdubkdyzisgih`.
2. **Swipe & 30-Day Trial (`supabase/migrations/20261221120000_vyom_swipe_dating.sql`)**:
   - Fixed `vyom_can_message_user_v1(uuid)` regression so it preserves `private.vyom_users_same_social_bracket_v1` (teen-to-teen verified chat from `20261218184308`) while revoking chat after Swipe unmatch.
   - Removed the automatic bulk existing-user rollout grant from the migration and moved it to a gated `service_role`-only function `vyom_grant_existing_adult_trials_v1(p_cutoff timestamptz)` so it cannot execute until cutoff approval.
   - Added `dating_trial_audit_logs` for idempotent signup/rollout trial grant auditing.
3. **Dual-Bucket R2 Media (`supabase/migrations/20261221130000_r2_dual_bucket_media_assets.sql`, `supabase/functions/_shared/r2_media_storage.ts`, `supabase/functions/r2-media/index.ts`)**:
   - Added `bucket_name` column (default `'vyom'`) to `public.media_assets`.
   - Updated `r2-media` to route new uploads to `R2_PRIVATE_BUCKET_NAME` (`vyom-private-media`, falling back to `R2_BUCKET_NAME` if unset) while reading/deleting existing assets from their recorded `bucket_name` (`vyom` or `vyom-private-media`), preserving all existing `vyom` / `cdn.mygopal.in` media.
4. **Live Edge Function Mirrors**: Mirrored `export-account-data` (v8) and `identity-verification` (v7) into `supabase/functions/`.
5. **Dart Formatting**: Formatted 9 modified Dart files so `dart format --output=none --set-exit-if-changed lib/ test/` passes with exit code 0.

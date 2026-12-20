# VYOM Production Deployment Checklist

**Target Project:** `rfqfydxhdubkdyzisgih` (`ap-south-1`)  
**Date:** 2026-12-20

## 1. Pre-Deployment Verification Gates

- [x] Verify `calculate_profile_completion_v1`, `admin_review_age_restriction_v1`, `vyom_is_admin_v1`, `conversation_participants`, `user_notifications_event_type_check`, `admin_audit_logs_action_check`, and `verify_my_adult_dob_v1` in live database.
- [x] Mirror live `20261220*` migrations into `supabase/migrations/`.
- [x] Fix `vyom_can_message_user_v1` teen-chat regression and remove automatic bulk trial grant from `20261221120000_vyom_swipe_dating.sql`.
- [x] Pass `dart format --output=none --set-exit-if-changed lib/ test/`.
- [ ] Pass `flutter test --no-pub` (in progress / record exact output).
- [ ] Pass `admin_panel` unit tests and `npm run build` (in progress / record exact output).
- [ ] Install `deno` and `supabase` CLI or run in CI to execute pgTAP (`supabase/tests/*.test.sql`) and `deno check` on Edge Functions.

## 2. Database Migrations Pending Deployment (Owner Review Required)

Do **not** deploy without reviewing against live schema and confirming rollback safety:

1. `supabase/migrations/20261218135500_support_admin_mutations_atomic.sql`
   - Adds `admin_add_support_note_v1` and `admin_update_support_ticket_status_v1` required by `admin_panel/src/app/api/admin/route.ts`.
2. `supabase/migrations/20261221130000_r2_dual_bucket_media_assets.sql`
   - Additive column `media_assets.bucket_name` (default `'vyom'`), preserving all existing objects.
3. `supabase/migrations/20261220120000_google_play_billing.sql`
   - Adds `play_purchase_records`, `vyom_record_play_purchase_v1`, and `user_entitlements` billing columns.
4. `supabase/migrations/20261221120000_vyom_swipe_dating.sql`
   - Adds Swipe tables/RPCs and `dating_trial_audit_logs`.
   - **Owner Approval Required:** Existing-user 30-day trial rollout (`public.vyom_grant_existing_adult_trials_v1(p_cutoff)`) must NOT be executed until the exact cutoff timestamp and eligibility query are approved.

## 3. Edge Function Secrets Required in Supabase

Set in Supabase Dashboard / CLI (`supabase secrets set`) without committing values:

1. **Dual-Bucket R2:**
   - `R2_PRIVATE_BUCKET_NAME=vyom-private-media`
2. **Guardian Consent Email Delivery:**
   - `RESEND_API_KEY`
   - `GUARDIAN_CONSENT_FROM_EMAIL`
   - `GUARDIAN_CONSENT_APP_URL`
3. **Google Play Billing:**
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`
   - `ANDROID_PACKAGE_NAME=com.connect.vyom`
   - `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` (for `google-play-rtdn`)

## 4. Edge Function Deployments Pending

1. Deploy `r2-media` (only after `20261221130000_r2_dual_bucket_media_assets.sql` is applied and `R2_PRIVATE_BUCKET_NAME` is set).
2. Deploy `verify-play-purchase` and `google-play-rtdn` (after `20261220120000_google_play_billing.sql` and `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`).
3. Deploy `send-swipe-match-notification` (after `20261221120000_vyom_swipe_dating.sql`).
4. Re-deploy `call-turn-credentials`, `send-incoming-call-notification`, and `ai-wingman` (fail-closed rate-limit / fallback fixes).

## 5. Manual External Configuration & Device Tests

- [ ] Google Play Console: Create & activate `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits`; grant service account `View financial data` & `Manage orders` permissions; configure Pub/Sub RTDN push endpoint to `google-play-rtdn`.
- [ ] Two real Android devices: Verify FCM token registration (`call_push_tokens` > 0), TURN credential fetch (`turn_credential_cache` > 0), voice call, and video call end-to-end.
- [ ] GitHub sync: Resolve GitHub 403 push/PR permissions so `fix/notification-and-support-routing` can be pushed and merged to `main`.

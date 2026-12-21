# VYOM Remaining Blockers

**Date:** 2026-12-20  
**Repository branch:** `fix/notification-and-support-routing`

## 1. Pending Production SQL Deployments (Require Review & Owner Approval)

1. **`supabase/migrations/20261215020000_admin_ai_provider_config.sql`**
   - **Blocker:** `public.admin_ai_provider_config` does not exist in live DB (`rfqfydxhdubkdyzisgih`). `admin_panel/src/app/api/admin/route.ts` queries this table on `GET ?action=overview` and fails with 500 when it is missing.
2. **`supabase/migrations/20261218135500_support_admin_mutations_atomic.sql`**
   - **Blocker:** `admin_add_support_note_v1` and `admin_update_support_ticket_status_v1` do not exist in live DB; Admin Panel support note/status actions fail until applied.
3. **`supabase/migrations/20261221130000_r2_dual_bucket_media_assets.sql`**
   - **Blocker:** `public.media_assets.bucket_name` column does not exist in live DB; required before deploying dual-bucket `r2-media`.
4. **`supabase/migrations/20261220120000_google_play_billing.sql`**
   - **Blocker:** `play_purchase_records` and `vyom_record_play_purchase_v1` are not deployed; required for Google Play Billing verification.
5. **`supabase/migrations/20261221120000_vyom_swipe_dating.sql`**
   - **Blocker:** All 7 `vyom_swipe_*` RPCs are not deployed yet.
   - **Owner Approval Required:** Existing-user 30-day trial rollout (`public.vyom_grant_existing_adult_trials_v1(p_cutoff)`) must not be executed until the exact cutoff timestamp and eligibility query are approved.

## 2. Missing Supabase Edge Function Secrets (Names Only)

1. `R2_PRIVATE_BUCKET_NAME` (`vyom-private-media`) — required for dual-bucket `r2-media`.
2. `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, `GUARDIAN_CONSENT_APP_URL` — required for `guardian-consent` email delivery.
3. `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `ANDROID_PACKAGE_NAME`, `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` — required for `verify-play-purchase` and `google-play-rtdn`.

## 3. External Console / Platform Configuration

1. **Google Play Console:** Create & activate `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits`; grant service account `View financial data` & `Manage orders` permissions; configure Pub/Sub RTDN push endpoint.
2. **Supabase Auth Dashboard:** Enable Leaked Password Protection (HIBP) if desired.
3. **GitHub Sync:** Previous GitHub write attempts returned HTTP 403; branch `fix/notification-and-support-routing` requires push/PR permissions to sync with `origin/main`.

## 4. Tooling & Device Test Blockers

1. **Deno & Supabase CLI / pgTAP:** `deno` and `supabase` CLI are not installed locally in PATH (and `npx` PowerShell wrapper is blocked by ExecutionPolicy; `npx.cmd` works for Node tools), so `supabase/tests/*.test.sql` pgTAP suites and `deno check` on Edge Functions could not be executed locally.
2. **Dart Analyzer Warnings:** `dart analyze lib test` reported **0 errors**, **86 warnings** (85 `invalid_null_aware_operator` / `unnecessary_non_null_assertion` in `lib/features/onboarding/screens/step17_review_submit_screen.dart` + 1 `unused_import` in `vyom_swipe_matches_screen.dart` which was fixed locally), and **12 info** lints.
3. **Two-Device Android Testing (`REQUIRES DEVICE TEST`):** `call_push_tokens` (0 rows) and `turn_credential_cache` (0 rows) remain unverified on physical hardware; two real Android devices are required to verify FCM token registration, TURN credentials, voice call, and video call end-to-end.

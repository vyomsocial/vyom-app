# VYOM Security Blockers

**Date:** 2026-12-20

## 1. Hard Security & Compliance Blockers (Must Resolve Before Feature Enablement)

1. **Google Play Billing Credentials & Product Verification (`BLOCKED`)**
   - `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` and `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` are absent in Supabase Edge Function secrets.
   - Live `verify-play-purchase` (v4) still references legacy `vyom_silver_monthly` / `vyom_gold_monthly` / `vyom_velvet_black_monthly` product IDs and returns 503.
2. **Guardian Consent Email Delivery (`BLOCKED`)**
   - `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, and `GUARDIAN_CONSENT_APP_URL` are absent in Supabase secrets; 12–17 Teen Mode accounts cannot receive guardian verification emails.
3. **Dual-Bucket R2 Secret (`BLOCKED` for `r2-media` deploy)**
   - `R2_PRIVATE_BUCKET_NAME` (`vyom-private-media`) must be set in Supabase secrets and `20261221130000_r2_dual_bucket_media_assets.sql` must be applied before deploying updated `r2-media`.
4. **Admin Panel `update_user_flag` Audit Logging (`NEEDS FOLLOW-UP`)**
   - `admin_panel/src/app/api/admin/route.ts` updates `profiles` directly via `service_role` for `is_verified`, `is_official`, `is_premium`, `is_suspended` instead of using the existing audit-logging RPCs (`admin_set_member_verification`, `admin_set_member_premium`, `admin_set_member_suspension`).
5. **pgTAP & Deno Verification (`BLOCKED` locally)**
   - `supabase` CLI and `deno` are unavailable in the local environment; `supabase/tests/vyom_swipe_dating.test.sql`, `supabase/tests/google_play_billing.test.sql`, and `deno check` must run in CI before deploying `20261221120000` and `20261220120000`.
6. **Physical Device Calling & FCM (`REQUIRES DEVICE TEST`)**
   - `call_push_tokens` (0 rows) and `turn_credential_cache` (0 rows) in live DB; two real Android devices are required to verify end-to-end voice/video calls and push notifications.
7. **GitHub Push / PR Sync (`BLOCKED`)**
   - Previous GitHub write attempts returned HTTP 403; branch `fix/notification-and-support-routing` cannot be pushed/merged until repository write permissions are restored.

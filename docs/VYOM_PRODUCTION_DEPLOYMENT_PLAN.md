# VYOM Production Deployment Plan

**Date:** 2026-12-20  
**Target:** Supabase `rfqfydxhdubkdyzisgih` (`ap-south-1`), Cloudflare R2, Admin Panel (`admin.vyomsocial.com`), Flutter Android App

---

## Phase 1 — Safe Immediate SQL & Admin Panel Deployment (After Owner Approval)

1. **Apply `20261215020000_admin_ai_provider_config.sql`**
   - Resolves `GET /api/admin?action=overview` 500 error in Admin Panel.
2. **Apply `20261218135500_support_admin_mutations_atomic.sql`**
   - Enables `admin_add_support_note_v1` and `admin_update_support_ticket_status_v1` for Admin Panel support ticket management.
3. **Apply `20261221130000_r2_dual_bucket_media_assets.sql`**
   - Adds `media_assets.bucket_name` (`DEFAULT 'vyom'`).
4. **Set R2 Secret & Deploy `r2-media`**
   - Set Supabase Edge Function secret `R2_PRIVATE_BUCKET_NAME=vyom-private-media`.
   - Deploy `supabase/functions/r2-media` (only after `20261221130000` is live).
   - Verify existing `cdn.mygopal.in` and `vyom` bucket reads still resolve, and a test upload writes to `vyom-private-media`.
5. **Re-deploy Hardened Core Edge Functions**
   - `call-turn-credentials`, `send-incoming-call-notification`, `ai-wingman`.

---

## Phase 2 — CI / Staging pgTAP & Edge Function Verification

Run in CI or an environment with `supabase` CLI + `deno` installed:

```bash
deno check supabase/functions/**/*.ts
deno test --allow-env supabase/functions/_shared/google_play_billing.test.ts
supabase test db
```

---

## Phase 3 — Swipe & 30-Day Trial Rollout (After pgTAP Pass + Cutoff Approval)

1. Apply `20261221120000_vyom_swipe_dating.sql`.
2. Deploy `supabase/functions/send-swipe-match-notification`.
3. **Owner Approval Gate:** Review eligible adult count and exact `p_cutoff` timestamp, then execute `SELECT public.vyom_grant_existing_adult_trials_v1('<APPROVED_CUTOFF_ISO>');` once.

---

## Phase 4 — Google Play Billing Rollout (After Play Console Setup)

1. Configure `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits` in Google Play Console and set `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `ANDROID_PACKAGE_NAME=com.connect.vyom`, and `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` in Supabase secrets.
2. Apply `20261220120000_google_play_billing.sql`.
3. Deploy `verify-play-purchase` and `google-play-rtdn`.

---

## Phase 5 — Guardian Consent & Physical Device Verification

1. Configure `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, `GUARDIAN_CONSENT_APP_URL` in Supabase secrets.
2. Complete two-device Android testing for FCM push tokens (`call_push_tokens`), Metered TURN (`turn_credential_cache`), voice/video calls, R2 uploads, and Play Billing sandbox purchases.

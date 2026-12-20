# VYOM Edge Function Comparison Report

**Date:** 2026-12-20  
**Supabase Project:** `rfqfydxhdubkdyzisgih` (`ap-south-1`)

## 1. Deployed vs Local Edge Functions

| Edge Function | Live Version | `verify_jwt` | Local Source | Key Differences (Live vs Local) | Missing Secrets (Names Only) | Recommended Action |
|---|---|---|---|---|---|---|
| `r2-media` | v26 | `true` | Yes (updated locally) | Live v26 uses single `R2_BUCKET_NAME` (`vyom`). Local source updated for dual-bucket (`vyom` legacy + `vyom-private-media` new uploads via `media_assets.bucket_name`), preserving v26 `delete-keys` registry cleanup. | `R2_PRIVATE_BUCKET_NAME` | Apply `20261221130000_r2_dual_bucket_media_assets.sql`, set `R2_PRIVATE_BUCKET_NAME=vyom-private-media`, then deploy `r2-media`. |
| `call-turn-credentials` | v4 | `true` | Yes | Local adds fail-closed handling for `vyom_check_edge_rate_limit_v1` errors/non-boolean returns. Live v4 has `METERED_APP_DOMAIN` and `METERED_SECRET_KEY` configured. | None (`METERED_APP_DOMAIN`, `METERED_SECRET_KEY` present) | Re-deploy local `call-turn-credentials` after review. |
| `send-incoming-call-notification` | v4 | `true` | Yes | Local adds fail-closed handling for dismiss rate-limit RPC errors/non-boolean returns. Live v4 has `FIREBASE_SERVICE_ACCOUNT_JSON` configured. | None (`FIREBASE_SERVICE_ACCOUNT_JSON` present) | Re-deploy local `send-incoming-call-notification` after review. |
| `verify-play-purchase` | v4 | `true` | Yes | **Major mismatch:** Live v4 maps `vyom_silver_monthly` / `vyom_gold_monthly` / `vyom_velvet_black_monthly` and lacks `google_play_billing.ts` + `play_purchase_records` RPC. Local maps `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits` with Google Play Developer API v3 verification. | `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `ANDROID_PACKAGE_NAME` | Do not deploy until `20261220120000_google_play_billing.sql`, Play Console products, and `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` are configured. |
| `guardian-consent` | v2 | `false` | Yes | Live v2 matches local `guardian-consent` (atomic challenge creation, `verify_jwt=false` so guardians can open email links without a VYOM session). | `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, `GUARDIAN_CONSENT_APP_URL` | Configure the 3 email/app URL secrets in Supabase to enable live guardian email delivery. |
| `delete-account` | v10 | `true` | Yes | Live v10 matches local `delete-account` + `account_deletion.ts` (deletes conversations, storage objects, R2 `delete-user`, `call_push_tokens`, and auth user). | None | Verified in sync; no deployment needed. |
| `export-account-data` | v8 | `true` | Yes (mirrored) | Live v8 was missing from repo; mirrored into `supabase/functions/export-account-data/index.ts`. | None | Mirrored locally; no deployment needed. |
| `identity-verification` | v7 | `true` | Yes (mirrored) | Live v7 was missing from repo; mirrored into `supabase/functions/identity-verification/{index.ts,provider.ts}`. Fails closed (`503 provider_not_configured`). | External verification provider credentials (when chosen) | Mirrored locally; no deployment needed. |
| `ai-wingman` | v8 | `true` | Yes | Live v8 still contains `buildSmartWingmanReply` canned fallback. Local removes the canned fallback and fails explicitly when provider/rate-limit fails. | None (`GEMINI_API_KEY` present) | Re-deploy local `ai-wingman` after review. |
| `send-swipe-match-notification` | Not deployed | — | Yes | Local-only; depends on `20261221120000_vyom_swipe_dating.sql` (`vyom_claim_swipe_match_notification_v1`, `vyom_finish_swipe_match_notification_v1`). | None (`FIREBASE_SERVICE_ACCOUNT_JSON` present) | Deploy after `20261221120000_vyom_swipe_dating.sql` is applied. |
| `google-play-rtdn` | Not deployed | — | Yes | Local-only; depends on `20261220120000_google_play_billing.sql`. | `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `GOOGLE_PLAY_RTDN_VERIFICATION_TOKEN` | Deploy with Play Billing rollout. |

## 2. Live Secrets Inventory (Names Only)

Verified present in Supabase project `rfqfydxhdubkdyzisgih`:
`FIREBASE_SERVICE_ACCOUNT_JSON`, `GEMINI_API_KEY`, `METERED_APP_DOMAIN`, `METERED_SECRET_KEY`, `R2_ACCESS_KEY_ID`, `R2_ACCOUNT_ID`, `R2_BUCKET_NAME`, `R2_SECRET_ACCESS_KEY`, `SUPABASE_ANON_KEY`, `SUPABASE_DB_URL`, `SUPABASE_JWKS`, `SUPABASE_PUBLISHABLE_KEYS`, `SUPABASE_SECRET_KEYS`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL`, `vyomsocial.metered.live`.

# VYOM — Batch E Billing & Entitlements Report (`P0-03`)

Date: 2026-12-07  
Scope: `P0-03` Paywall / Google Play Billing & Server-Side Entitlements

## Summary of Changes

| Component | Status | Implementation |
| --- | --- | --- |
| Server Entitlements Schema | Fixed in SQL migration (`NOT DEPLOYED`) | Added `public.user_entitlements` (authenticated read-only own row; writes restricted to `service_role`) and `public.vyom_get_my_entitlement_v1()` RPC in [202612071005_batch_e_billing_entitlements.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071005_batch_e_billing_entitlements.sql). |
| Play Purchase Verification Edge Function | Implemented in Edge Function source (`NOT DEPLOYED`) | Added [verify-play-purchase/index.ts](file:///c:/Users/Administrator/Desktop/Vyom/supabase/functions/verify-play-purchase/index.ts) validating JWT, `productId` allowlist, SHA-256 `purchaseToken` deduplication, and `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` presence. |
| Flutter Billing & Paywall Integration | Implemented in Flutter | Added [billing_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/billing_service.dart) (`BillingService`) and wired live server entitlement refresh into [paywall_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/subscriptions/screens/paywall_screen.dart). |

## External Blockers (`BLOCKED BY EXTERNAL CONFIGURATION`)

Live Google Play Billing checkout and receipt verification cannot be completed locally without:
1. Google Play Console subscription product IDs (`vyom_silver_monthly`, `vyom_gold_monthly`, `vyom_velvet_black_monthly`).
2. `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` and `ANDROID_PACKAGE_NAME` secrets configured on Supabase Edge Functions, plus Google Play Developer API OAuth receipt verification.
3. Adding `in_app_purchase` (`flutter pub get`) and testing on a Play-signed physical Android device with a license-tester account.

# VYOM — Billing Release Decision (`P0-03`)

**Date:** December 7, 2026  
**Selected Path:** **Option B — Free-Only Initial Public Release**

## 1. Rationale
- `pubspec.yaml` does not include `in_app_purchase`, no Google Play Console product IDs are configured, and `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` is not configured in this environment.
- `supabase/functions/verify-play-purchase/index.ts` is currently a `503` server-side placeholder (`play_receipt_verification_pending`) and cannot verify real Google Play Developer API receipts without Play Console credentials.

## 2. Implementation Status
- `BillingService.isBillingEnabled` (`lib/core/services/billing_service.dart`) is set to `false`.
- `BillingService.verifyPlayPurchase` returns `false` immediately when `!isBillingEnabled`.
- Paid membership entry points in `SettingsScreen` (`Manage` button) and `ExperiencesHubScreen` (`Membership Tiers` tile) are hidden when `!BillingService.isBillingEnabled`.
- `SettingsScreen` explicitly displays `"Free Tier • Subscriptions unavailable in this release"`.
- `PaywallScreen` and `SubscriptionTiersScreen` remain non-transactional and state that paid memberships are not available.
- All free features remain fully functional.

## 3. External Dependencies Required to Enable Option A Later
1. Google Play Console app & subscription product IDs (`vyom_silver_monthly`, `vyom_gold_monthly`, `vyom_velvet_black_monthly`).
2. `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` secret in Supabase Edge Functions + complete OAuth2 JWT exchange & Play Developer API `purchases.subscriptionsv2.get` verification in `verify-play-purchase`.
3. `in_app_purchase` SDK integration and Google Play Real-Time Developer Notifications (RTDN) webhook handling.

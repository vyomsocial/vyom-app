# Google Play Billing setup

The client uses Play Billing for product discovery and purchase UI. A purchase
is not an entitlement until `verify-play-purchase` confirms it through the
Google Play Developer API and records it in Supabase. Do not grant access from
the client purchase status or receipt alone.

## Play Console products

Create these exact product IDs for the `com.connect.vyom` Android app:

| Product ID | Play product type | App treatment |
|---|---|---|
| `vyom_premium` | Subscription | Premium membership; configure at least one active base plan and offer. |
| `vyom_profile_boost` | One-time product | Consumable; each Play-confirmed quantity grants profile-boost credits. |
| `vyom_call_credits` | One-time product | Consumable; each Play-confirmed quantity grants call credits. |

Set availability and prices in Play Console. The app displays localized price
and availability returned by Google Play; it does not contain price fallbacks.
Before selling either credit product, connect its balance to the corresponding
in-app feature. The authenticated `vyom_consume_billing_credit_v1` RPC
atomically consumes one credit, but existing profile-boost and call flows still
need to call it at the moment each benefit is used.

Use an internal testing track to exercise a real Play purchase, pending payment,
cancellation, restore, subscription renewal/expiry, and refund/revoke. Test
with Play-licensed tester accounts and a build signed with the Play-recognized
certificate. No APK/AAB is built as part of this source change.

## Google service account

1. Enable the **Google Play Android Developer API** in the Google Cloud project
   for the service account.
2. Link/invite the service account in Play Console for this app. Grant the
   Play Console permissions required to view purchases and manage orders and
   subscriptions (including acknowledgement and consumption).
3. Store the service account JSON as the Edge Function secret
   `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`. Never commit the JSON or private key.

The function uses these Supabase environment values:

| Name | Purpose |
|---|---|
| `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` | Google API service-account credentials. |
| `ANDROID_PACKAGE_NAME` | Optional package override; defaults to `com.connect.vyom`. |
| `GOOGLE_PLAY_RTDN_SECRET` | High-entropy shared secret for Pub/Sub push notifications. |
| `SUPABASE_URL` | Supabase project URL (provided to Edge Functions). |
| `SUPABASE_ANON_KEY` | Used to validate the caller's bearer token. |
| `SUPABASE_SERVICE_ROLE_KEY` | Used server-side for eligibility, purchase ledger, rate limit, and entitlement RPCs. |

Configure `verify-play-purchase` with Supabase JWT verification enabled. Configure
the `google-play-rtdn` function with JWT verification disabled because Google
Pub/Sub does not send a Supabase JWT; the handler authenticates the push using
`GOOGLE_PLAY_RTDN_SECRET` in the `key` query parameter and re-queries Google
before applying any state change. Treat the full push URL as a secret and
restrict who can publish to its Pub/Sub topic. Subscription and one-time
notification types are reconciled from current Developer API state, not trusted
as purchase proof.

## Database and deployment

`supabase/migrations/20261220120000_google_play_billing.sql` is an additive
migration: it extends the existing entitlement table and adds the hashed-token
ledger and server RPCs. Apply it through the approved Supabase migration process
before deploying the Edge Functions or releasing a client that exposes billing.
Do not recreate the existing entitlement table or apply this migration directly
to production without the usual review and backup.

The SQL and function changes in this repository are source changes only. They
do not establish that the migration or functions are deployed, that Play
products exist, or that Google credentials and notification delivery work.

## Local checks

From the repository root, run:

```powershell
flutter pub get
dart format --set-exit-if-changed lib test
flutter analyze
flutter test test/batch_e_billing_test.dart test/vyom_official_badge_test.dart
deno test --allow-env supabase/functions/_shared/google_play_billing.test.ts
supabase test db
```

The SQL test `supabase/tests/google_play_billing.test.sql` covers adult-only
eligibility, duplicate-token idempotency, credit consumption/refunds,
subscription cancellation/expiry, and separation from identity verification.

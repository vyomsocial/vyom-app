# Guardian consent verification

The guardian-consent Edge Function requires these Supabase Edge Function
secrets:

- `RESEND_API_KEY`
- `GUARDIAN_CONSENT_FROM_EMAIL` — a verified Resend sender email address.
- `GUARDIAN_CONSENT_APP_URL` — the HTTPS origin serving
  `/guardian-consent/verify`.

Configure values through Supabase secret management; never put their values in
source code, migrations, client configuration, or logs. If a required value is
missing or invalid, consent email requests return an error and do not mark
consent verified.

The consent token expires after 24 hours and can be redeemed once. A distinct
single-use guardian revocation token is retained for up to two years. Requests
are serialized per account, limited to one every 60 seconds and five per hour.
The database stores only SHA-256 token hashes. Approval, decline, revocation,
challenge invalidation, profile status changes, and audit records are
transactional database operations.

An accepted Resend API request is not proof of inbox delivery. The app reports
provider acceptance only and continues to require a server-verified guardian
decision before teen social eligibility is activated.

The migration and Edge Function must be reviewed and deployed through the
approved release process. This document does not authorize production changes.

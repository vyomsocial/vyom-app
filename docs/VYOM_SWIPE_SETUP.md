# VYOM Swipe setup

VYOM Swipe is separate from Speed Dating. Candidate selection and every swipe
are authorized by Supabase; a client-side age check or locally stored swipe is
not sufficient to create a match.

## Database contract

Apply `supabase/migrations/20261221120000_vyom_swipe_dating.sql` only after
review and through the approved Supabase migration process. It is additive to
the current adult eligibility, profile privacy, block/report, chat, and
entitlement schema. It adds:

- Private swipe actions and canonical, unique match pairs. Clients can read
  their own actions and active matches, but cannot write either table.
- Server-side candidate filtering and keyset pagination through
  `vyom_swipe_candidates_v1`.
- Adult-only `vyom_swipe_record_v1`, which serializes each pair, prevents
  repeated swipes, creates exactly one mutual match, and creates the existing
  authorized chat handoff in the same transaction.
- `vyom_swipe_unmatch_v1`; unmatch and block revoke chat authorization, while
  preserving historical match rows.
- A notification outbox with service-role-only claim/finish RPCs.
- A persistent 30-day trial timestamp in `user_entitlements`. Existing eligible
  adults receive the one-time trial from migration application time; new
  accounts use their Auth signup time. Repeated requests do not reset it.

`social_preferences.dating_enabled` is the explicit dating-discovery opt-in.
The RPC for changing it requires an eligible adult and respects the existing
profile privacy/discoverability settings. Individual card fields are
allowlisted and filtered by their corresponding visibility settings. Distance
is returned only as a 5 km bucket; coordinates, contact fields, and private
profile attributes are never returned.

Basic swipes and mutual matches remain available after the trial. The local
entitlement schema accepts the approved `plus`, `pro`, and `elite` tier names,
but the existing Play catalog still provisions only `vyom_premium`. No new Play
product IDs, tier prices, or premium limits are inferred here. Connect the
approved plan products to the central entitlement verifier before gating any
premium-only Swipe benefits.

## Match notifications

Deploy `supabase/functions/send-swipe-match-notification` with Supabase JWT
verification enabled. It verifies the caller is a participant in an active
match, claims persisted recipient events, and sends a generic FCM data message
to the existing `call_push_tokens` registry. The message does not contain a
name, photo, or relationship details. The Android app displays a private
notification and opens the Swipe matches list when tapped.

The function uses the existing server-side `FIREBASE_SERVICE_ACCOUNT_JSON`
credential and Supabase Edge Function environment values. Do not copy the
service-role key or Firebase credentials into Flutter or commit them. Failed
deliveries remain pending and are retried when an authenticated participant
opens the matches list. No Supabase migration or Edge Function is deployed by
this source change.

## Validation

Run the focused checks from the repository root:

```powershell
dart format --set-exit-if-changed lib/features/swipe lib/core/routes lib/core/services/call_push_notification_service.dart test/swipe_profile_model_test.dart
flutter analyze
flutter test test/swipe_profile_model_test.dart
supabase test db supabase/tests/vyom_swipe_dating.test.sql
```

The pgTAP source exercises adult and teen authorization, profile redaction,
pass/like persistence, duplicate rejection, mutual matching, unmatch, block,
report filtering, opt-out, and trial persistence. A database-backed
concurrency test and live FCM delivery test still require a configured Supabase
test project and are not implied by the source test.

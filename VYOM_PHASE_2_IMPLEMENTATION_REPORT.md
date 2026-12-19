# VYOM Phase 2 Implementation Report

Reporting date: 2026-12-17

## Scope

This report covers the attached Phase 2 implementation requirements. No production
database migration, Edge Function, Cloudflare, Google, Play Console, or RLS
change was made. No commit, push, deployment, user-data deletion, or production
resource change was made.

## Emergency Release Addendum — 2026-12-17

The current age policy is under 12 blocked, ages 12–17 social-only, and ages
18+ social plus dating. The following updates supersede earlier statements in
this report that treated pending guardian consent as a blanket social-access
block:

- Eligible teens can enter approved social routes while consent is pending or
  verified; typed guardian email alone never verifies consent.
- Dating, matchmaking, dating subscriptions, and calling remain adult-only and
  are guarded by server-persisted eligibility, including direct route entry.
- The Discover tab/route is adult-only because it contains dating discovery;
  Explore, communities, profiles, and safeguarded chat remain social routes.
- Under-12 DOB submission is rejected in Flutter, and onboarding verifies DOB
  through the existing `verify_my_dob_v2` backend contract before saving a
  profile. Preventing Auth-provider account creation itself remains a backend
  signup-contract dependency.
- Onboarding completion treats adult dating preferences as not applicable to
  teens, and setup errors avoid displaying raw backend exception details.
- Play Store metadata and this guide still require review against the final
  release build, enabled SDKs, production data flows, and Play Console forms.

The repository was inspected on the current branch
`fix/notification-and-support-routing`, which has existing unstaged and
untracked work. Nothing was staged, committed, pushed, or discarded.

## Files Inspected

The implementation and audit inspected the Flutter architecture, Supabase
migrations and Edge Functions, Admin Panel, notification model and screen,
MainShell chat subscriptions, chat unread RPC, support tables and RPC, billing
service, R2 media service, community services, and Ads references.

Key inspected files include:

- `lib/features/main_shell.dart`
- `lib/core/services/database_service.dart`
- `lib/core/services/auth_service.dart`
- `lib/core/services/storage_media_service.dart`
- `lib/core/services/billing_service.dart`
- `lib/core/widgets/adult_only_route_gate.dart`
- `lib/core/utils/adult_eligibility.dart`
- `lib/features/onboarding/screens/quick_signup_setup_screen.dart`
- `lib/features/notifications/models/notification_payload.dart`
- `lib/features/notifications/screens/notifications_screen.dart`
- `lib/features/chat/services/unread_message_subscription_policy.dart`
- `lib/features/community/models/community_feed_post_model.dart`
- `lib/features/community/widgets/community_feed_section.dart`
- `lib/features/experiences/services/advanced_experiences_service.dart`
- `lib/features/help/services/support_ticket_service.dart`
- `lib/features/subscriptions/screens/subscription_tiers_screen.dart`
- `admin_panel/src/app/api/admin/route.ts`
- `admin_panel/src/app/page.tsx`
- `supabase/functions/r2-media/index.ts`
- `supabase/functions/verify-play-purchase/index.ts`
- `supabase/migrations/20261130054900_realtime_chat.sql`
- `supabase/migrations/20261211160000_support_helpdesk_threads.sql`
- `supabase/migrations/20261212180000_complete_support_ticketing_system.sql`
- `supabase/migrations/20261214150000_teen_mode_12_plus_eligibility.sql`
- `supabase/migrations/20261214160000_fix_verify_dob_display_name.sql`
- `supabase/migrations/202612071005_batch_e_billing_entitlements.sql`
- `docs/VYOM_BACKEND_RPC_CONTRACTS.md`

## Files Modified

- `PLAY_STORE_RELEASE_GUIDE.md`
- `VYOM_PHASE_2_IMPLEMENTATION_REPORT.md` (this report)
- `admin_panel/src/app/api/admin/route.ts`
- `admin_panel/src/app/page.tsx`
- `docs/VYOM_BACKEND_RPC_CONTRACTS.md`
- `lib/core/routes/app_routes.dart`
- `lib/core/services/auth_service.dart`
- `lib/core/services/database_service.dart`
- `lib/core/services/storage_media_service.dart`
- `lib/core/utils/adult_eligibility.dart`
- `lib/core/widgets/adult_only_route_gate.dart`
- `lib/features/auth/widgets/email_auth_bottom_sheet.dart`
- `lib/features/codex/screens/codex_screen.dart`
- `lib/features/community/models/community_feed_post_model.dart`
- `lib/features/community/screens/circle_detail_screen.dart`
- `lib/features/community/widgets/community_feed_section.dart`
- `lib/features/experiences/services/advanced_experiences_service.dart`
- `lib/features/help/screens/support_helpdesk_screen.dart`
- `lib/features/main_shell.dart`
- `lib/features/notifications/models/notification_payload.dart`
- `lib/features/notifications/screens/notifications_screen.dart`
- `lib/features/onboarding/data/onboarding_data.dart`
- `lib/features/onboarding/screens/onboarding_flow_screen.dart`
- `lib/features/onboarding/screens/quick_signup_setup_screen.dart`
- `lib/features/onboarding/screens/step02_age_eligibility_screen.dart`
- `lib/features/onboarding/screens/step08_relationship_prefs_screen.dart`
- `lib/features/onboarding/screens/step09_social_discovery_screen.dart`
- `lib/features/onboarding/screens/step15_consent_screen.dart`
- `lib/features/onboarding/screens/step16_preview_screen.dart`
- `lib/features/onboarding/screens/step17_review_submit_screen.dart`
- `lib/features/profile/screens/edit_profile_screen.dart`
- `lib/features/profile/screens/profile_detail_screen.dart`
- `lib/features/profile/screens/profile_screen.dart`
- `lib/features/safety/screens/trust_center_screen.dart`
- `test/adult_eligibility_test.dart`
- `test/adult_only_routes_test.dart` (new)
- `test/community_feed_post_model_test.dart`
- `test/notification_payload_test.dart`
- `test/storage_media_service_test.dart`

`COPILOT_AUDIT_PHASE_1.md` is an existing untracked audit file and was
preserved without modification.

## FIXED AND VERIFIED

The following format/whitespace result was verified in the session before Phase 2:

- `dart format` on changed Dart files: exit 0.
- `git diff --check`: exit 0.

No broader test, analyzer, or build result is reported as passed.

## FIXED WITHOUT FINAL TEST/BUILD EXIT

### Teen safety and guardian consent

- Teen consent is no longer inferred from a typed guardian email.
- The route gate uses backend-persisted account eligibility and consent status.
- Eligible teen social routes remain available while consent is pending or
  verified; declined or unavailable status fails closed.
- Adult-only routes require backend-confirmed adult eligibility.
- Quick signup now requires a mobile number and profile photo.
- Quick signup rechecks username availability immediately before profile submission.
- Signup/onboarding uses `verify_my_dob_v2` and does not simulate verification.
- Dating discovery is gated both in tab rendering and direct route handling.
- Dating preferences are omitted from teen onboarding previews, profile views,
  and profile editing; dating actions are also hidden unless the current account
  is server-confirmed adult-eligible.
- The editable age field was made read-only so an unverified client age cannot
  be substituted during profile edits.

### R2 voice-intro deletion

- A strict `deleteObject` path now surfaces R2 deletion failures.
- Voice-intro metadata is deleted only after R2 deletion succeeds.
- Failed deletion preserves retryability and does not silently clear metadata.
- R2 and legacy storage behavior are separated.

### Community RPC fallback safety

- Removed direct-table fallback writes for:
  - `record_swipe`
  - `join_community`
  - `toggle_community_post_like`
  - `submit_community_poll_vote`
  - `create_community_comment`
- Removed alternate parameter-name retries for `record_swipe`.
- Poll result parsing now validates the RPC response.
- Poll result failures display a retryable feed error instead of fake results.
- The exact observed RPC request and response contracts are documented in
  `docs/VYOM_BACKEND_RPC_CONTRACTS.md`.

### Notification reading and routing

- Structured `event_type`, `entity_id`, and `actor_id` remain preferred.
- Legacy `type` remains a fallback.
- The parser already handles friend, community, direct-message, support, and
  compatibility event names.
- Notification tap routing validates UUID-shaped targets before opening profile,
  post, chat, community, or support destinations.
- Missing and malformed IDs fall back rather than crashing.
- The Notifications screen now subscribes to `user_notifications` Realtime
  changes for the signed-in user.
- Loading failures are visible and retryable.
- Mark-one and mark-all failures are no longer swallowed in the UI.

### Notification delivery

- Direct Flutter INSERT operations into `user_notifications` were removed.
- Community invite and social-action notification writes now log that server
  notification delivery is pending an approved backend RPC.
- This avoids weakening RLS or treating a prohibited client insert as success.

### Chat unread system

- `main_shell.dart` does not subscribe to `messages.receiver_id`.
- Message Realtime uses `sender_id != currentUserId` plus conversation and RLS
  authorization.
- Unread counts use the existing `get_my_chat_inbox` RPC, which counts unread
  messages by `conversation_id`, `sender_id`, and `is_read`.
- Realtime refreshes are debounced and subscriptions are disposed.

### Support and Admin Panel

- Added an Admin Panel Support tab.
- Added support ticket list/search/status filtering.
- Added support ticket detail, visible conversation, audit events, member
  reply, internal-note, and status-update UI.
- Admin API routes use existing authorized backend tables and the existing
  `admin_reply_support_ticket_v1` RPC for member replies.
- Internal notes are marked `is_internal_note=true` and are not rendered as
  member-visible replies.
- Member-visible replies remain separate from internal notes.

## IMPLEMENTED BUT NOT VERIFIED

- Teen route gate against live Supabase data.
- Notification Realtime subscription and visible error handling.
- Community RPC failure handling.
- Admin support workflow build and runtime behavior.
- R2 deletion behavior.
- Android release build.

## BLOCKED BY BACKEND

### F-04 notification delivery RPC

No approved notification-write RPC or Edge Function contract was found in the
checked-in migrations or Flutter code. Direct inserts are therefore not used.
Backend owners must provide and deploy the secure contract, exact parameters,
response, authorization checks, and event mappings.

### Six community RPC contracts

Existing call sites are documented in
`docs/VYOM_BACKEND_RPC_CONTRACTS.md`. The backend implementations, deployed
signatures, and authorization behavior still require verification for:

- `create_community_comment`
- `get_community_poll_results`
- `join_community`
- `record_swipe`
- `submit_community_poll_vote`
- `toggle_community_post_like`

### Guardian consent verification

`verify_my_dob_v2` currently stores pending guardian consent and can return
`eligible: true` with `pending_verification`. The Flutter gate is defensive and
does not treat pending consent as verified. The backend must separately implement
verified guardian consent transitions and server-side access gates.

### Support permission granularity

Support API actions now require the general admin check and the matching
`support.read` or `support.respond` permission through the existing
`admin_has_permission` RPC. The service-role support operations and
`admin_reply_support_ticket_v1` call remain server-side. The deployed permission
RPC and Admin Panel runtime/build still require verification.

### Hybrid Ads

No checked-in Flutter or Admin Ads implementation was found. No AdMob SDK,
AdMob configuration, campaign delivery RPC, hidden-campaign-safe query, or
feed placement model contract was found.

The existing database tables/configuration from the requirements were not found
as checked-in migrations. Ads remain blocked until backend contracts and
configuration are supplied.

### Play Billing

The existing Flutter `BillingService` has `isBillingEnabled=false`.
The existing `verify-play-purchase` Edge Function validates product IDs and
purchase token format but intentionally stops with
`play_receipt_verification_pending` because live Play receipt verification
requires Play Console OAuth exchange.

No Play SDK purchase flow or restore-purchases flow is implemented.

## BLOCKED BY EXTERNAL CONFIGURATION

- Google AdMob app ID and ad unit IDs.
- Production Google Play Billing product/subscription IDs.
- Play Developer API service-account or OAuth configuration.
- Google Play package signing and console setup.
- Valid R2 secrets and production CDN configuration, to be managed outside the
  Flutter/production deployment layer.
- Firebase/APNs/FCM delivery configuration for general notifications.

## NOT IMPLEMENTED

- AdMob SDK integration.
- VYOM/Google ad feed insertion.
- Ads hide/report UI.
- Ad impression/click recording.
- Admin campaign and creative management.
- Google Play purchase, restore, pending, refund, and entitlement UI flow.
- Two-device real calling verification.
- Full Android widget/integration test pass.

## Security Findings

- Direct notification writes have been removed from the Flutter client.
- `COPILOT_AUDIT_PHASE_1.md` remains an untracked local security/audit file and
  was not added to source or published.
- No service-role key or private credential was added to Flutter.
- The Admin Panel continues to keep the Supabase service-role key server-side.
- Internal support notes are represented with `is_internal_note=true`; API/UI
  rendering does not expose them as member replies.

## Verification Status

### Commands and exact results

- `dart format` on changed Dart files: exit 0; latest run checked 34 files and
  formatted 1. A small final age-preview condition change followed that run;
  the shell stalled before a final formatter rerun.
- `git diff --check`: exit 0 before the final age-profile/notification edits;
  the final post-edit attempt did not complete because the command shell became
  unresponsive.
- Focused Flutter tests:
  `flutter test --no-pub --concurrency=1 --reporter expanded test/adult_eligibility_test.dart test/adult_only_routes_test.dart test/notification_payload_test.dart test/storage_media_service_test.dart test/community_feed_post_model_test.dart`
  did not produce an exit code; the run stalled at Flutter startup/test loading
  and was stopped.
- `flutter analyze` reached `Analyzing Vyom...` but did not produce diagnostics
  or a final exit code before being stopped.
- Final `git status --short --branch` could not be recaptured after the shell
  became unresponsive. The last successful snapshot was on
  `fix/notification-and-support-routing`, with existing modified files and
  untracked audit/report/contract/test files; no commit or push was made.
- Full Flutter suite and Android release build were not completed.
- Admin Panel `npm run build` first failed with exit 1 because PowerShell
  blocked `npm.ps1`; retrying via `npm.cmd` produced no output or final result
  and was stopped.

No analyzer error/warning/info counts, test counts, or build success are claimed
without captured final output.

### Play Store configuration inspected

- Android application ID: `com.connect.vyom`.
- Flutter version: `1.0.3+4`; no version bump was made.
- Release signing is conditional on local key configuration; the bundle and
  signature have not been verified.
- Target/compile SDK values are resolved through Flutter Gradle variables and
  the merged manifest has not been built/inspected.
- Launcher and splash resources, privacy-policy URL, and account-deletion URL
  are present in the checked-in project/release guide.
- The Data Safety list remains an implementation inventory, not a verified
  Play Console declaration. SDK collection/sharing, actual production behavior,
  permissions, age audience, and Play Console policy forms require manual
  confirmation.

## Backend Changes Required

1. Approve and deploy a secure notification-write RPC/Edge Function.
2. Add or verify all six community RPC implementations and contracts.
3. Add server-side guardian-consent verification and access gates.
4. Verify support permission checks for support read/respond operations.
5. Add or verify the Ads campaign, creative, settings, delivery, analytics,
   and report RPC/table contract.
6. Complete live Play receipt verification and Play purchase integration.

## Cloudflare Changes Required

- Maintain existing `r2-media` contract and `vyom` bucket.
- Configure any missing production CDN and R2 credentials outside Flutter.
- Configure ad-creative upload purpose/media asset rules if backend contract
  is expanded.

## Google Configuration Required

- AdMob app registration and production/test ad unit setup.
- Play Developer API credentials and live subscription verification.
- Production Play product/subscription IDs.
- Google app signing and SHA configuration as applicable.

## Remaining Manual Verification

- Two physical Android devices for calling.
- Real-device login, onboarding, uploads, deep links, and notification taps.
- Live Supabase and R2 credentialed tests.
- Live Play purchase/restore/pending/refund tests.
- Live AdMob no-fill/fill and age-safety tests.

## Release Readiness

VYOM is not release-ready. Core defensive fixes and Admin support UI work are
partial, but the notification RPC, community RPC deployment, verified guardian
consent transitions, Ads, Play billing, complete test suite, analyzer, Android
build, and physical-device verification remain blockers. Eligible teens retain
social access while consent is pending; pending consent does not unlock adult
features.

## Phase 3 follow-up: age-matched teen social access

- Added the local migration
  `supabase/migrations/20261217100000_age_matched_teen_social_chat.sql` to
  restore same-age teen direct messaging, follows, friend requests, public
  Explore posts, and age-matched Communities while keeping adult/teen
  interactions blocked.
- Calls remain 18+ through the existing adult-only policy and a database
  trigger. Community chat uses the existing `sender_id` column; the earlier
  adult-only migration referenced a nonexistent `user_id` column and is
  corrected.
- Added SQL pgTAP coverage in
  `supabase/tests/teen_social_age_bracket.test.sql` for age-matched teen access,
  cross-age denial, and calls remaining adult-only.
- This migration has **not** been run or deployed. Production schema access
  remains unavailable, and the terminal became unresponsive during validation.
  The SQL test, Flutter analyzer/test suite, Android release bundle, and final
  worktree status therefore have no new verified exit codes.
- The six community RPCs, approved notification-write contract, trusted
  guardian-consent provider, and production R2/Play verification remain
  backend or release blockers; this local change does not implement or claim
  those dependencies are resolved.

# VYOM Release Readiness Report

## Remediation Update — December 6, 2026

The current release gate supersedes the older historical checklist below:

- The paywall and tier screen now clearly state that paid memberships are
  unavailable; prices and recurring-charge claims were removed. Billing is
  excluded from this release and no purchase flow was added.
- Account deletion now removes owned Storage objects and call-push tokens
  before deleting the Auth user. Three isolated cleanup-order/failure tests
  pass. Database cascades, remote Storage behavior, and session revocation
  still require staging verification.
- The upload keystore and key properties exist locally and the keystore
  contains a private-key entry. Its fingerprint is recorded in the final audit;
  the Play Console's approved upload identity must still be confirmed.
- There are 36 migration files and the `202612030001` version is duplicated.
  The migration history for any environment is unknown; neither migration was
  renamed and no remote migration was applied.
- The pgTAP plan and statically counted assertion calls both equal 87. SQL was
  not executed because PostgreSQL, Supabase CLI, and Docker are unavailable.
- A fresh serial Flutter run passed 94 tests. Full analysis is being rerun after
  fixing the three recorded unused-code warnings. APK/AAB packaging and
  signature verification remain pending.
- The Metered credential-rotation endpoint exists, but no TURN rotation
  scheduler is defined in this repository. The `pg_cron` job in the call
  migration enforces maximum call duration; it does not rotate TURN credentials.

**Readiness:** Not approved for production.  
**Historical build/test record:** The APK build and `37/37` test result below
were recorded before this verification and were not reproduced in Round 3.

## Historical Release Checklist
- [x] Secrets removed from Flutter client (`supabase_constants.dart`)
- [x] `flutter test` passes 37/37 tests
- [x] Release APK built (`78.0MB`)
- [ ] Configure `GEMINI_API_KEY` secret in Supabase Edge Functions for live AI Wingman responses (see `VYOM_BLOCKERS.md`)
- [ ] Configure Google Play Billing / Agora / Biometric ML SDKs when ready for store release (see `VYOM_BLOCKERS.md`)

## Round 3 Verification Gate (2026-12-05)

The following are source-level changes and focused test results, not proof that
remote Supabase policies are deployed or secure at runtime.

- [x] Replace message-row broadcasts with authorized database streams; typing
  broadcasts contain only a boolean state, use private channels, and are
  guarded by participant/block-aware Realtime policies.
- [x] Expire stale received typing state and clear it when the channel is
  disconnected or reauthorized.
- [x] Keep protected media URLs short-lived (60 seconds) and refresh/recheck
  protected images and videos at a 40-second cadence. Previously issued bearer
  URLs are not instantly revocable.
- [x] Add a forward-only block-aware chat-partner profile RPC migration and
  three pgTAP assertions; the migration has not been applied or runtime-tested.
- [x] Add a forward-only typing-read policy correction requiring private
  channels and an assertion that non-private typing rows are not readable.
- [x] Add a forward-only `verification-docs` JPEG/MP4 allowlist and pgTAP cases
  for owner-path uploads, owner/admin reads, and non-owner denial. Size limit
  remains unset pending a product requirement.
- [x] Focused tests passed: typing state (5), storage-media service (3),
  profile-media detail (1), privacy center (1), onboarding/profile (15).
- [x] Complete Flutter test suite passed serially (93 tests).
- [x] Targeted Dart analysis passed for modified Dart sources and tests.
- [ ] Full `flutter analyze` returned three warnings outside the Round 3
  modified files in
  `speed_dating_screen.dart`, `secret_crush_screen.dart`, and
  `profile_detail_screen.dart`; none are in files changed for this round.
- [ ] Reconcile duplicate migration version `202612030001` against every
  environment's migration history. Do not rename either historical migration
  until reconciliation is complete.
- [ ] Resolve the 10 MB `photos` bucket limit for Vibe reels. The bucket is
  shared with post uploads; 30 seconds is a duration limit, not a byte-size
  requirement.
- [ ] Execute SQL/pgTAP tests in a disposable local environment. Static
  assertion count and plan now both equal 87; no SQL database, Supabase CLI, or
  `pg_prove` runtime was available.
- [ ] Verify remote bucket configuration, Realtime deployment settings,
  blocked-user behavior, video playback revocation, and TURN rotation on
  staging/devices before production.

## Release continuation and app audit

- [x] Correct bookmark persistence reporting so local state is changed only
  after persistence succeeds.
- [x] Show an explicit retryable error when the VIP events request fails,
  instead of treating the failure as an empty event list.
- [x] Apply explicit loading, error, empty and retry states to the Community
  Events section, which also previously hid request failures.
- [ ] Decide whether composite Discover, Search, and Speed Dating views should
  show a partial-data warning when optional event results fail; they retain
  best-effort behavior. See finding 6 in the release continuation report.
- [x] Roll back optimistic event/place saves and show an error when persistence
  fails.
- [x] Replace the unverified static membership/verification badge with an
  unavailable status.
- [x] Changed-file formatting and targeted analysis passed; serial full test
  suite passed 93 tests.
- [ ] Full analysis has three warnings in untouched files; see the release
  continuation report.
- [ ] Current release APK retry is in progress after the first Gradle run
  stopped reporting progress. Do not treat the old, previously recorded APK
  as evidence; verify the new output and signature before distribution.
- [ ] Re-run targeted analysis for `community_events_section.dart` and the
  serial Flutter tests after the APK build completes.

See `VYOM_ROUND3_VERIFICATION_REPORT.md` for the detailed evidence, test
commands, migration risks, and staging/production steps. See
`VYOM_PRODUCTION_RELEASE_REPORT.md` for this continuation's app-audit findings
and pending APK verification.

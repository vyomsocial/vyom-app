# VYOM Production Roadmap

## Remediation Update — December 6, 2026

- Paid subscriptions are explicitly out of scope until Google Play Billing,
  server-side purchase verification, and entitlement handling are implemented.
  UI copy no longer promises a price, purchase, or recurring charge.
- Account-deletion source cleanup now removes scoped profile/reel/verification
  and conversation-attachment objects, then call-push tokens, then the Auth
  account. Unit tests cover scoping and fail-closed ordering. This is not
  evidence of database cascade or Storage behavior in staging.
- The existing Android upload keystore is configured locally and has a
  private-key entry. The intended Play Console identity and release artifact
  signing still need verification.
- Full serial Flutter tests passed (94). The complete analysis rerun is in
  progress after removing two unused imports and one unreferenced private
  widget builder.
- Migration history remains unknown, including duplicate version
  `202612030001`. No remote migrations were applied.

**Updated:** December 5, 2026  
**Readiness:** Not production-ready; source-level changes still require local,
staging, and device verification.

## Architecture

- Flutter/Dart client, Supabase Auth/Postgres/Storage/Realtime.
- Pure WebRTC calling with Metered TURN credentials.
- No Docker-based application architecture, Agora, or LiveKit.

## Gate 1 — Resolve migration and product blockers

- [ ] Reconcile the duplicate `202612030001` migration versions against the
  migration history in every environment. Do not rename or delete either
  migration until owners confirm what has been applied.
- [ ] Confirm the 10 MB `photos` bucket limit is acceptable for Vibe reels.
  The bucket is shared by post and reel uploads; the upload UI currently allows
  up to 30 seconds but does not define an independent reel byte limit.
- [ ] Confirm deployed Storage bucket settings and legacy bucket/object
  inventory. Repository migrations do not establish the `private-media`
  bucket's current configuration. Approve a verification upload size; the
  forward migration allows the current JPEG/MP4 verification flows but leaves
  the bucket size unset.

## Gate 2 — Local database and authorization verification

- [ ] Provision a disposable local Supabase/PostgreSQL environment.
- [ ] Resolve the migration-version conflict before running a fresh migration
  chain; verify the forward-only profile RPC migration
  `20261205193000_block_aware_chat_partner_profiles.sql` is included.
- [ ] Execute the pgTAP suite and confirm all 87 assertions pass. The current
  plan/count was statically checked; no SQL test was executed in this review.
- [ ] Exercise Storage authorization and upload size/MIME constraints through
  the local Storage API.
- [ ] Exercise private typing and call-signal Realtime channel authorization,
  including blocked/non-participant users and malformed payloads.

## Gate 3 — Flutter validation and device QA

- [ ] Complete `dart format --set-exit-if-changed`, targeted analysis, and full
  `flutter analyze`; record any existing findings separately from regressions.
- [ ] Run the focused typing, storage-media, profile-media, privacy, onboarding,
  and complete Flutter test suites sequentially.
- [ ] Test voice/video calls on real Android devices: permissions, incoming
  notifications, STUN/TURN connectivity, call termination, app background and
  foreground, network switching, and reconnect behavior.
- [ ] Verify Metered credential rotation is actively scheduled in the deployed
  environment. The repository contains an authenticated rotation endpoint but
  no in-repository scheduled caller was found. Calls fall back to STUN-only
  when TURN credentials are unavailable.
- [ ] Verify image/video signed-URL refresh, playback stop on block, and
  authorization denial on refresh. Previously issued signed URLs are bearer
  URLs and cannot be assumed instantly revocable.
- [ ] Perform end-to-end regression checks for authentication/onboarding,
  profiles/privacy, feed, stories, Vibe, explore, follow/friend requests, chat,
  attachments, calls, notifications, communities, events, reporting/blocking,
  account deletion, settings, and monetization.

## Gate 4 — Staging sign-off

- [ ] Review the migration plan and backup/rollback steps with the database
  owner. Apply migrations only to staging after migration history has been
  reconciled.
- [ ] Confirm deployed RLS, `realtime.messages` policies, bucket visibility,
  MIME allowlists, and file-size limits; do not infer deployed state from
  repository SQL.
- [ ] Run two-account staging tests for both directions of blocking, history
  visibility, read receipts, attachments, calls, profile media, and signed URL
  refresh after access changes.
- [ ] Verify logs and user-visible loading/error/empty states without exposing
  credentials or private media references.

## Gate 5 — Production approval

- [ ] Require passing local and staging checks, security review of the final
  migration set, approved reel-size requirement, and device QA evidence.
- [ ] Reconcile and archive migration history for every target environment.
- [ ] Confirm production secrets and scheduled jobs through the approved
  operator process; never place secret values in client code or reports.
- [ ] Prepare monitoring, rollback, incident-response, privacy, and store
  compliance sign-offs before any production change.

## Current Round 3 status

Implemented source changes include private state-only typing broadcasts with
server authorization, typing-state expiry, short-lived signed-media refresh,
the 10 MB shared `photos` cap, blocked-chat history filtering, and a
block-aware chat-partner profile RPC. These changes are not equivalent to
deployed or runtime-verified security. The duplicate migration version, absent
local SQL tooling, reel-size decision, remote Storage configuration, and device
verification remain release blockers. See
`VYOM_ROUND3_VERIFICATION_REPORT.md` for evidence and executed test results.

## Release continuation status

- Bookmark, event-loading (including the Community Events section), and
  optimistic save error handling were corrected in the current app-audit
  continuation. The hard-coded membership/verification label was replaced
  with an unavailable status.
- Formatting and targeted analysis passed for the changed Dart files; the
  serial Flutter suite passed 93 tests. Full analysis completed with three
  warnings in untouched files.
- The first release APK build stopped reporting progress during Gradle
  resource merging. It was stopped and retried with cached outputs; the retry
  is still in progress. APK packaging and artifact signature/metadata/ABI
  verification must complete before the artifact can be considered usable.
- Re-run targeted analysis and serial Flutter tests for the additional
  Community Events UI change after the build completes.
- The source audit was not a full manual end-to-end test of all app modules.
  Remote backend behavior, security policy deployment, and real-device call
  behavior remain unverified. See `VYOM_PRODUCTION_RELEASE_REPORT.md`.

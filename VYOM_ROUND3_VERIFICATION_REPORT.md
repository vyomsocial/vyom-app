# VYOM Round 3 Security Verification Report

## Follow-up — December 6, 2026

- The current source adds retryable account-deletion cleanup in
  `supabase/functions/delete-account/account_deletion.ts`: scoped Storage
  prefixes (including conversation attachments), call-push tokens, and Auth
  deletion are ordered so any cleanup failure prevents Auth deletion. The
  three local Node tests pass. Staging integration and DB cascade verification
  remain **not tested**.
- Flutter's serial full test suite now passes 94 tests after the billing
  preview was made explicit. `dart format .` completed. The three recorded
  static-analysis warnings were fixed; the final full analysis is running.
- Static migration inventory found 36 SQL files, the duplicate
  `202612030001` version, and exactly 87 pgTAP assertion calls for
  `plan(87)`. No SQL test, remote history query, or deployment was performed.
- The call enforcement migration schedules maximum-duration cleanup with
  `pg_cron`; it does not schedule TURN credential rotation. The rotation
  endpoint needs a separately configured secure scheduler. Operator and
  physical-device verification remain required.
- Android upload-keystore material exists locally; release builds and artifact
  signature checks remain pending at the time of this addendum.

**Review date:** December 5, 2026  
**Scope:** Repository source, migrations, tests, and local Flutter checks  
**Overall status:** **Not production-ready.** No remote database, Storage, Realtime,
or deployment changes were made.

## Executive summary

- No confirmed Critical vulnerability was found in the reviewed source.
- Three forward-only source corrections were added: the chat-partner profile RPC
  now checks current block/message authorization, and typing-channel reads now
  require a private channel as well as an authorized participant; a
  verification-media MIME allowlist was also added. These migrations have not
  been applied or runtime-tested.
- `flutter test --concurrency=1` passed all 93 tests. Targeted analysis passed.
  Full `flutter analyze` returned three warnings in untouched files.
- The pgTAP suite has 87 assertion calls and `plan(87)`, but the SQL suite was
  not executed. PostgreSQL, Supabase CLI, Docker, and `pg_prove` were unavailable.
- Production/staging remains blocked by duplicate migration versions, unknown
  applied migration history, the shared 10 MB photo/reel limit decision, and
  unverified remote settings and device behavior.

## Files changed in this round

- `supabase/migrations/20261205193000_block_aware_chat_partner_profiles.sql`
- `supabase/migrations/20261205194000_require_private_chat_typing_reads.sql`
- `supabase/migrations/20261205195000_verification_media_mime_allowlist.sql`
- `supabase/tests/chat_authorization.test.sql`
- `lib/features/chat/services/chat_typing_event.dart`
- `lib/features/chat/screens/individual_chat_screen.dart`
- `test/chat_typing_event_test.dart`
- `pubspec.yaml` and `pubspec.lock` (declare the test's `fake_async` dependency)
- `VYOM_RELEASE_READINESS.md`
- `VYOM_PRODUCTION_ROADMAP.md`
- `VYOM_STORAGE_SECURITY_REPORT.md`
- `VYOM_ROUND3_VERIFICATION_REPORT.md`

The workspace is not a Git repository, so a complete base-to-worktree change
list cannot be independently generated. The list above is based on the
available session record; prior-round media and migration changes may also be
present.

## Findings

| # | Severity | File | Lines | Vulnerability | Confidence |
|---|----------|------|-------|---------------|------------|
| 1 | 🟠 HIGH | [202612030001_chat_partner_profiles_rpc.sql](supabase/migrations/202612030001_chat_partner_profiles_rpc.sql) | 33-43 | The `SECURITY DEFINER` chat-partner RPC authorized disclosure from a retained conversation without checking current block/message eligibility. A forward replacement adds that check; remote rollout is unverified. | 9/10 |
| 2 | 🟠 HIGH | [20261205184000_secure_chat_typing_broadcasts.sql](supabase/migrations/20261205184000_secure_chat_typing_broadcasts.sql) | 9-30 | Typing SELECT policies checked conversation participation and block state but did not require the channel's `private` flag. Forward migration `20261205194000` now requires private reads; runtime channel authorization remains unverified. | 8/10 |
| 3 | 🟠 HIGH | [202612030001_chat_partner_profiles_rpc.sql](supabase/migrations/202612030001_chat_partner_profiles_rpc.sql) and [202612030001_fix_personality_source_answers_hash_default.sql](supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql) | 1 | Both migrations have version `202612030001`. Applied history is unknown, so fresh-install and upgrade behavior cannot safely be reconciled or either filename changed yet. | 9/10 |
| 4 | 🟡 MEDIUM | [202611280003_trust_verification.sql](supabase/migrations/202611280003_trust_verification.sql) | 93-155 | The bucket is private and owner/admin scoped; a forward migration now allows the current JPEG/MP4 upload formats, but no size limit is defined and rollout is unverified. | 9/10 |
| 5 | 🟡 MEDIUM | [202612060003_photos_bucket_upload_limits.sql](supabase/migrations/202612060003_photos_bucket_upload_limits.sql) | 32-59 | The 10 MB server-side cap applies to the shared `photos` bucket, including Vibe video uploads. The picker permits 30-second videos but no separate byte-size requirement was found; product approval is needed. | 9/10 |
| 6 | 🟡 MEDIUM | [storage_media_service.dart](lib/core/services/storage_media_service.dart) | 25-26, 73 | Signed media URLs last 60 seconds and are refreshed/re-authorized by clients, but an already-issued URL is a bearer URL and cannot be assumed instantly revocable after a block. | 9/10 |
| 7 | 🟡 MEDIUM | [202611280003_trust_verification.sql](supabase/migrations/202611280003_trust_verification.sql) | 99-117 | A dynamic cleanup drops any whole Storage policy whose expression mentions `verification-docs`. A custom multi-bucket policy could lose unrelated bucket access; inspect actual policies before applying this migration to any environment. | 7/10 |
| 8 | 🟡 MEDIUM | [index.ts](supabase/functions/call-turn-credentials/index.ts) and [webrtc_call_controller.dart](lib/features/call/services/webrtc_call_controller.dart) | 301-319; 393 | The repository contains a secret-authorized TURN rotation endpoint but no scheduled caller was found. If external rotation is not configured, calls fall back to STUN-only connectivity. Remote scheduling is unknown. | 7/10 |

### Finding status

1. **Chat-partner RPC:** Fixed in repository by
   `20261205193000_block_aware_chat_partner_profiles.sql`. It preserves the
   current 11-column RPC return shape and checks
   `vyom_can_message_user_v1`. Tests cover access before blocking and denied
   lookup from both sides after blocking. **Fixed in source; migration
   application and runtime behavior not verified.**
2. **Private typing reads:** Fixed in repository by the new
   `20261205194000_require_private_chat_typing_reads.sql`. It recreates only the
   two named SELECT policies and requires `private` for both the permissive
   policy and restrictive guard. The pgTAP test adds a non-private-row read
   denial assertion. **Fixed in source; not SQL/runtime verified.**
3. **Duplicate migration version:** **Pending manual reconciliation.** Do not
   rename either historical migration until every environment's applied
   migration history is known.
4. **Verification document limits:** JPEG/MP4 are encoded in source by
   `20261205195000_verification_media_mime_allowlist.sql`; size limit remains
   **pending a product requirement**. Migration/API behavior is unverified.
5. **10 MB reel limit:** **Pending product approval.** Do not raise or lower the
   limit without the media requirement.
6. **Signed URL lifetime:** The client mitigation is implemented; the bearer
   token limitation remains by design. **Runtime revocation not verified.**
7. **Dynamic policy cleanup:** **Pending environment inspection.** No remote
   policy inventory was queried.
8. **TURN rotation:** **Pending operator verification.** No external schedule
   or Metered service behavior was exercised.

## Chat, Realtime, and block authorization

- `individual_chat_screen.dart` uses `typing:<conversation UUID>` with a
  private channel. The broadcast is only `{"is_typing": boolean}`; malformed
  payloads and extra identity/message fields are rejected by the client helper.
- Actual message rows are read through the authorized Postgres Changes stream,
  not the typing broadcast. The Realtime SQL policies bind the topic to a
  conversation, the authenticated participant, and
  `vyom_can_message_user_v1`.
- The new forward migration additionally requires `private` on typing reads.
  The SQL suite models RLS subscription authorization, but no real WebSocket
  subscription or channel-join test was run.
- Chat history, conversation access, read-state changes, call signaling, chat
  attachments, and profile lookups use participant/block checks in the
  reviewed policies/functions. The authorization tests retain existing records
  while hiding blocked history. Unblocking does not bypass current privacy and
  connection eligibility.
- `ChatTypingState` expires stale indicators after three seconds and resets on
  channel reauthorization/disconnect. Unit tests cover malformed/forged
  payloads, expiry, rapid updates, reset, and disposal.
- Direct SQL/policy behavior is source-reviewed only; local pgTAP and live
  Realtime execution were unavailable.

## Signed media and Storage

- `StorageMediaService` centralizes signed URL creation at 60 seconds and
  provides a 40-second playback refresh interval.
- Protected image/video paths request a fresh URL through the authorization
  helper; refresh failures fail closed. Video screens stop/replace controllers
  when access is revoked or refresh fails.
- A 60-second lifetime is not immediate revocation. A copied URL may remain
  usable until expiry, and local caches/device behavior were not tested on
  devices.
- `photos` is configured non-public in the migration. RLS permits eligible
  public content reads while private profile references use visibility checks;
  supported post/reel MIME types are retained and Storage configuration plus
  policies cap uploads at 10 MB. Existing stricter `photos` bucket limits are
  preserved by the follow-up migration. Client checks are supplementary.
- `avatars`, `private-profile-media`, and `profile-photos` are configured as
  private buckets with image MIME restrictions and path/visibility or
  conversation   authorization. `verification-docs` is owner/admin scoped and now has a
  forward JPEG/MP4 MIME allowlist; it still has no migration-defined size cap.
- No migration creating `private-media` was found. Its presence and settings
  are unknown. Legacy public URL references may remain in profile data; the
  current client resolves supported references through the media service, but
  remote legacy-object behavior was not tested.
- No Storage API tests were run. Repository policy does not prove that the
  corresponding remote bucket and policies are deployed.

## Migration order and compatibility

Repository filename order around the reviewed changes is:

1. `20261205161600_p0_chat_block_authorization.sql`
2. `20261205184000_secure_chat_typing_broadcasts.sql`
3. `20261205190000_reconcile_call_realtime_policies.sql`
4. `20261205193000_block_aware_chat_partner_profiles.sql`
5. `20261205194000_require_private_chat_typing_reads.sql`
6. `20261205195000_verification_media_mime_allowlist.sql`
7. `202612060001_profile_media_storage_security.sql`
8. `202612060002_hide_blocked_chat_history.sql`
9. `202612060003_photos_bucket_upload_limits.sql`

The profile RPC replacement depends on `vyom_can_message_user_v1` from the P0
migration; the filename order satisfies that dependency. The `20261206` files
are one day later than this report date. A migration timestamp is an ordering
version, not a deployment schedule.

The duplicate `202612030001` version remains a blocker. No local migration
metadata, Git history, or per-environment applied-version records are
available. Supabase CLI behavior could not be exercised. Do not rename or
delete either migration; reconcile each environment's history with its
database owner first.

The P0 migration creates two named call-signal policies without dropping them
first; the forward `20261205190000` migration drops/recreates only those exact
policies. Do not rerun the historical P0 migration. The typing migrations and
the new private-read migration use explicit drop/recreate of named policies.
Other migration idempotency and partial-application behavior was statically
reviewed but not executed. The verification-documents policy cleanup described
above needs special review against each target environment's policy inventory.

## WebRTC and calling

- Source review found server-side call creation/authorization through
  `vyom_start_call_v1`, block-aware call-signal policies, authenticated TURN
  credential retrieval, and Android camera/microphone/foreground-service
  permissions.
- The Metered rotation endpoint requires its configured rotation header and
  the client explicitly falls back to STUN-only when TURN credentials are
  unavailable. No schedule invocation was found in repository migrations or
  source; an external scheduler may exist.
- Metered credentials, real NAT traversal, permission prompts, call
  notifications, background/foreground behavior, network switching,
  reconnects, and call cleanup were not verified on devices or against remote
  services.

## App-wide regression review

- The serial full Flutter suite passed 93 tests, including the relevant chat
  typing, storage media, profile media, privacy, onboarding/profile, and
  community tests.
- A broad static search for literal empty `onPressed`/`onTap` callbacks found
  no matches. A “Details coming soon” placeholder exists in Discover; the
  search alone does not establish whether an associated control is inert.
- This was not a manual end-to-end audit of every authentication, feed, story,
  community, events, account-deletion, monetization, and notification flow.
  Their remote behavior, failure states, pagination, and navigation remain
  unverified beyond existing automated tests.

## Tests and checks

### Executed

| Check | Result |
|---|---|
| `dart format --set-exit-if-changed` on the modified Dart files | Passed |
| Targeted `dart analyze` on modified Dart sources/tests | Passed: no issues |
| `flutter test --concurrency=1` | Passed: 93 tests |
| Focused chat typing tests | Passed: 5 |
| Focused storage media tests | Passed: 3 |
| Profile media detail test | Passed: 1 |
| Privacy center test, run independently | Passed: 1 |
| Onboarding/profile tests | Passed: 15 |
| Static pgTAP assertion count and plan check | 87 assertions; `plan(87)` |
| Migration filename ordering and duplicate-version inventory | Static review completed |

An earlier multi-file test invocation failed one privacy widget assertion
(`SMS or authenticator-based 2FA...` not found). The standalone privacy test and
the later serial full suite both passed. The failure appears timing/parallelism
related, but its precise cause was not established.

### Failed or incomplete

- Full `flutter analyze` completed with three warnings in untouched files:
  - `speed_dating_screen.dart:10` — unused import.
  - `secret_crush_screen.dart:7` — unused import.
  - `profile_detail_screen.dart:1277` — unused private method.
  The targeted analyzer on the modified files passed. Without a Git baseline,
  whether these warnings predate earlier rounds cannot be established.
- The first targeted analyzer invocation exceeded five minutes and was
  stopped; a subsequent targeted run completed successfully.

### Not run

- SQL syntax/runtime validation and pgTAP execution: no PostgreSQL, Supabase
  CLI, Docker, or `pg_prove` available.
- Realtime WebSocket/channel-join authorization tests.
- Storage HTTP authorization, MIME, and size tests.
- Remote policy/bucket/settings inspection, production migration status, or
  deployment.
- Real Android device, Metered service, STUN/TURN, notification, or
  background/network-switching tests.

## Safe next steps

### Before staging

1. Have each environment owner export/review applied migration versions and
   reconcile the duplicate `202612030001` entries. Do not rename either file
   until this is documented.
2. Review the complete migration chain and the target `storage.objects`
   policies, especially the verification-documents cleanup loop. Confirm no
   combined/custom policy would be removed.
3. Obtain product approval for the 10 MB shared post/reel cap and a
   `verification-docs` size limit. JPEG/MP4 are encoded in the forward
   migration; confirm that matches the required verification flow.
4. In a disposable local Supabase/PostgreSQL environment, run the complete
   migration chain and all 87 pgTAP assertions; add Storage API and Realtime
   channel tests. Never use production as the test database.
5. Apply the forward profile and typing-read migrations only to staging after
   the migration history is reconciled. Verify both blocking directions,
   unblocking rules, old-history visibility, message/read-state denial,
   attachments, calls, and profile media with two authenticated users.
6. Verify signed URL refresh/rejection and block-during-playback on devices.
   Record that previously issued URLs are not immediately revocable.
7. Confirm an external TURN rotation schedule exists and test TURN credentials
   and call connectivity on real networks.

### Before production

1. Require successful local and staging SQL/Storage/Realtime tests, clean
   migration reconciliation, approved upload limits, and device QA evidence.
2. Review backups, rollback steps, monitoring, privacy, and incident-response
   procedures with the responsible operators.
3. Confirm deployed Storage buckets, Realtime settings, scheduled jobs, and
   secret configuration through the approved operator process without copying
   secret values into source or reports.
4. Do not claim production readiness until these runtime checks and approvals
   are complete. No deployment or remote change was made during this review.

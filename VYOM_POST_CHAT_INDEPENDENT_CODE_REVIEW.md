# VYOM — Independent Post & Chat Document Code Review

Date: 2026-12-08

Scope: review only. No application implementation, migration, remote Supabase setting, or historical migration was changed during this review.

## Executive result

The reviewed client changes correctly make the intended post payload explicit and keep `chat-media` private, but the evidence is not sufficient for production readiness. Four actionable issues were identified and commented inline. The most important are database/feed enforcement of the public-versus-Circle invariant and non-idempotent media retry behavior.

## Findings

### P1 — Explore query does not enforce public-post eligibility

- File/method: [lib/core/services/database_service.dart](./lib/core/services/database_service.dart), `fetchCommunityPosts`.
- Evidence: the main query selects `community_posts` without `visibility = 'public'` and `community_id IS NULL`; the subsequent client filter removes only private rows and otherwise accepts the row.
- Status: Confirmed source issue. Exploitability depends on whether the deployed schema has an additional CHECK/trigger not present in the inspected migrations.
- Minimal safe fix: make the public Explore query explicitly filter both public visibility and null `community_id`; keep a separate Circle query. Enforce the same invariant in the database.
- Test evidence: `test/storage_media_service_test.dart` and `test/batch_c_social_features_test.dart` passed, but neither proves Explore row-level authorization. No runtime public-feed/RLS test passed.

### P1 — Community-post INSERT RLS does not bind visibility to Circle membership

- File/method: [supabase/migrations/202612010001_community_features.sql](./supabase/migrations/202612010001_community_features.sql), policy `Members can create their own community posts`.
- Evidence: policy checks `community_id IS NULL OR is_community_member(community_id)` but does not require null community IDs to be public or non-null IDs to be Circle visibility. The Dart payload is correct for the normal client path, but a hostile client can bypass that payload construction.
- Status: Confirmed in the inspected migration; existence of an uninspected remote CHECK/trigger remains unknown.
- Minimal safe fix: add a database CHECK/trigger or equivalent RLS predicate enforcing `(community_id IS NULL AND visibility = 'public') OR (community_id IS NOT NULL AND visibility = 'circle')`. Do not weaken membership checks.
- Test evidence: source inspection only. Remote policy behavior was not verified and no migration was deployed.

### P2 — Document picker rejects providers that return a path but no bytes

- File/method: [lib/features/chat/screens/individual_chat_screen.dart](./lib/features/chat/screens/individual_chat_screen.dart), `_sendDocumentAttachment`.
- Evidence: `pickFiles(withData: true)` is followed by `file.bytes`; null bytes immediately throw, although `PlatformFile.path` may be available on the same platform/provider.
- Status: Confirmed portability/reliability gap; not demonstrated on a physical device in this environment.
- Minimal safe fix: safely read the provided local path when bytes are null, then run the same empty-file, size, extension, MIME, and content validation before upload.
- Test evidence: no widget/device picker test passed. The final review test stalled while loading.

### P1 — Media upload/retry is not idempotent after an ambiguous message response

- File/methods: [lib/features/chat/screens/individual_chat_screen.dart](./lib/features/chat/screens/individual_chat_screen.dart), `_uploadAndSendChatMedia`; [lib/core/services/database_service.dart](./lib/core/services/database_service.dart), `sendMessageReturningRow`.
- Evidence: the message insert uses `.insert(...).select().single()`. If the insert commits but its response is lost, the caller sees null/throws, deletes the uploaded object, and Retry creates a new UUID/path and a new message. This can duplicate messages or leave a committed message pointing to a deleted object.
- Status: Confirmed design risk; requires a network/commit race to reproduce.
- Minimal safe fix: use a client-generated idempotency/message key and reconcile before retry/cleanup, or query for the exact attachment reference before deleting/reinserting. Only clean up after a definite insert failure.
- Test evidence: no retry race or duplicate-prevention test passed.

### P2 — Content-based document validation is not demonstrated

- File/method: [lib/features/chat/screens/individual_chat_screen.dart](./lib/features/chat/screens/individual_chat_screen.dart), `_sendDocumentAttachment`, and the delegated validator in `lib/core/services/storage_media_service.dart`.
- Evidence: the picker allowlist and validator use the filename/extension-derived MIME plus byte length/empty checks. The reviewed path does not demonstrate PDF magic-byte or equivalent content validation. A client-provided or misleading extension must not be the only type signal.
- Status: Confirmed source coverage gap; server-side Supabase validation was not available locally.
- Minimal safe fix: validate file signatures/content in the trusted upload boundary (and retain extension/MIME/size checks); reject mismatches before creating a message.
- Test evidence: storage service tests passed MIME/size/extension-oriented cases, but no malformed-content/signature test passed.

### P2 — Attachment representation is an ad-hoc string protocol

- File/methods: [lib/features/chat/screens/individual_chat_screen.dart](./lib/features/chat/screens/individual_chat_screen.dart), `_uploadAndSendChatMedia`, `_documentReference`, `_documentName`.
- Evidence: documents are serialized as `[DOCUMENT] filename` plus a newline and `vyom-private://...`; parsing relies on `substring(11)` and line position. Existing image/video tags remain backward-compatible for the current renderer, but the database has no structured attachment fields in this path.
- Status: Confirmed maintainability risk, not an immediate demonstrated exploit.
- Minimal safe fix: preserve legacy rendering while introducing a structured attachment representation/version or centralized parser with malformed-input handling.
- Test evidence: no runtime serialization/deserialization or receiver-rendering test passed.

## Positive checks

- [lib/core/services/database_service.dart](./lib/core/services/database_service.dart) explicitly writes `visibility = 'public'` for null Circle IDs and `visibility = 'circle'` for Circle posts, with nullable `community_id`.
- [lib/features/chat/screens/individual_chat_screen.dart](./lib/features/chat/screens/individual_chat_screen.dart) preserves `chat/<conversation>/<sender>/<uuid>.<extension>` paths, uses `[DOCUMENT]` rendering, checks `mounted` around asynchronous UI updates, disposes the text/scroll controllers, and resets progress on success/failure.
- [supabase/migrations/202612071003_batch_c_social_features.sql](./supabase/migrations/202612071003_batch_c_social_features.sql) defines `chat-media` as `public = false`; SELECT and INSERT policies check active membership, conversation participation, and sender ownership for the upload path. This is source evidence only, not remote verification.
- No public-bucket change, service-role key, migration deployment, or remote setting change was performed.

## Command evidence

Commands were run sequentially as requested:

| Command | Result |
|---|---|
| `flutter pub get` | Pass, exit 0; dependencies resolved, including `file_picker 8.3.7`. |
| targeted `dart format --output=none --set-exit-if-changed ...` | Pass, exit 0. |
| `flutter analyze --no-pub` | Fail/blocked, exit 1 after approximately 120 seconds; output remained `Analyzing Vyom...`; terminated, not a pass. |
| `flutter test --no-pub --concurrency=1 test/explore_post_and_chat_media_final_test.dart` | Fail/blocked, exit 1 after approximately 120 seconds at `00:00 +0: loading ...`; no test result was reported. |
| `flutter test --no-pub --concurrency=1 test/storage_media_service_test.dart` | Pass, exit 0; 8 tests. |
| `flutter test --no-pub --concurrency=1 test/batch_c_social_features_test.dart` | Pass, exit 0; 2 tests. |

The final Explore/chat test imports the full chat screen and did not complete loading. Earlier static-only checks are not treated as evidence for the final version.

## Required verification still missing

- Runtime public-post-without-membership test.
- Runtime Circle membership and cross-Circle access tests.
- Explore feed test proving Circle-only rows never appear.
- Runtime document picker, serialization/deserialization, receiver rendering, expired signed URL recovery, retry idempotency, and image/video regression tests.
- Supabase Storage/RLS tests for unauthorized upload, SELECT/download, DELETE, and cross-conversation access.
- Two physical devices/accounts testing sender and recipient behavior, signed URL expiry, retry, cancellation, and unsupported files.

## Separate verdicts

- Source review: **NOT CLEAR — actionable P1/P2 issues found.**
- Compilation/analyzer: **NOT VERIFIED — analyzer timed out/was terminated with exit 1.**
- Local tests: **PARTIALLY VERIFIED — 10 existing service/social tests passed; requested final review test did not load.**
- Remote database/Storage authorization: **NOT VERIFIED — only migration/source inspection was possible; nothing was deployed.**
- Two-device QA: **NOT VERIFIED — no physical-device run was performed.**
- Production ready: **NO.**

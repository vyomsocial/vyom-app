# VYOM App Audit — December 8, 2026 (Fresh Read-Only Pass)

## Executive verdict

**Not verified for public production release.** Core app and security work is present in source, and a release APK exists locally. However, this pass could not complete fresh Dart analysis or Flutter tests, the Supabase CLI/PostgreSQL/Deno tooling is unavailable, the remote migration history and policies were not checked, and the APK signature was not independently verified.

This report does not deploy migrations, change remote settings, inspect environment-file contents, or modify app source.

## Findings

| Severity | Finding | Evidence and impact | Status / action |
|---|---|---|---|
| P1 — release blocker | Duplicate historical migration version | Two source files share version `202612030001`: [chat partner RPC migration](supabase/migrations/202612030001_chat_partner_profiles_rpc.sql) and [personality hash migration](supabase/migrations/202612030001_fix_personality_source_answers_hash_default.sql). A later [post/chat remediation migration](supabase/migrations/20261208000100_post_chat_idempotency_visibility.sql) is present, but cannot resolve ambiguity about whether either duplicate was applied remotely. | Confirm migration history with the environment operator and reconcile without editing applied history. Do not run a production migration push until resolved. |
| P1 — verification blocker | Remote database, RLS, and Storage state remain unknown | The Dec 8 migration adds a community-post visibility invariant, restrictive policies, and a message idempotency index. Source defines `chat-media` with `public = false` and conversation/sender-scoped policies in [social features migration](supabase/migrations/202612071003_batch_c_social_features.sql), with block enforcement in [RLS remediation migration](supabase/migrations/202612071006_batch_a_rls_and_storage_remediation.sql). No Supabase CLI or `psql` is installed in this environment; no remote state was queried. | Apply and verify only through an approved staging process after migration-history reconciliation; run the four pgTAP suites there, including [community visibility](supabase/tests/community_posts_visibility.test.sql) and [chat authorization](supabase/tests/chat_authorization.test.sql). |
| P1 — verification blocker | Current analyzer and test runs did not complete | `flutter analyze --no-pub` stayed at `Analyzing Vyom...` for 60 seconds, produced no diagnostics, and was interrupted (exit 1). `flutter test --no-pub --concurrency=1` remained on the first test's loading line for 60 seconds, produced no further output, and was interrupted (exit 1). These are not code-failure results and must not be counted as passes. | Re-run in a functioning Flutter environment and retain full output and exit codes. The Dec 8 readiness report recorded 163/163 passing earlier, but that result was not reproduced in this pass. |
| P1 — release verification blocker | Release artifact is present but not verified | `build/app/outputs/flutter-apk/app-release.apk` exists (108,289,267 bytes; timestamp Dec 7). No AAB was found under `build/app/outputs/bundle`. `keytool`, `apksigner`, and `adb` were unavailable, so signature, package metadata, installation, and launch were not checked. | Verify signing certificate, application ID/version, install/launch, and Play distribution artifact in a release-capable Android environment. |
| P1 — operational verification | Two-device and live service workflows are unverified | The local source and tests do not establish remote RLS behavior, real recipient access to private media, FCM delivery, TURN credential rotation, or calls across devices/networks. Deno is unavailable for Edge Function checks. | Complete staging integration plus two-device QA for auth, chat/media, calls, notifications, account deletion, and moderation before public release. |
| P2 — product limitation | Paid subscriptions are not available | [Subscription tiers screen](lib/features/subscriptions/screens/subscription_tiers_screen.dart) labels tier prices and membership plans “Coming soon.” The current free-only launch posture is consistent with prior release reporting, but paid conversion/entitlements are not implemented for users. | Keep paid purchase claims disabled until Play Billing, restore, and server-side entitlement verification are ready. |
| P2 — maintainability | Database service remains a large singleton | [database_service.dart](lib/core/services/database_service.dart) still centralizes many data-access domains. This increases change coupling and makes focused testing harder; it is not by itself a release blocker. | Continue extracting repositories incrementally after release gates; avoid a broad rewrite during stabilization. |

## Source checks that looked sound

- Explore feed query explicitly filters `visibility = public`, null `community_id`, and non-private posts in [database_service.dart](lib/core/services/database_service.dart:2058); the feed helper filters returned rows again.
- Community post inserts explicitly set public versus Circle visibility in [database_service.dart](lib/core/services/database_service.dart:2306). The new migration adds database-level checks and policies, but they are **not remotely verified**.
- Chat media sends use a stable client UUID in the storage path and message record, reconcile before retry, and collapse same-process concurrent retries in [individual_chat_screen.dart](lib/features/chat/screens/individual_chat_screen.dart:986) and [chat_media_send_coordinator.dart](lib/features/chat/services/chat_media_send_coordinator.dart). The database unique index is source-only until migration application is confirmed.
- The client-source scan found no `service_role`/service-role key references under `lib/` or `android/`. This does not inspect ignored environment files or prove remote key restrictions; no environment-file values were read or included in this audit.

## Commands and environment

- `flutter --version`: Flutter 3.47.0 stable; Dart 3.13.0.
- `flutter analyze --no-pub`: interrupted after 60 seconds, exit 1, no diagnostics.
- `flutter test --no-pub --concurrency=1`: interrupted after 60 seconds, exit 1, first test still loading.
- Available tool check: `supabase`, `psql`, `deno`, `keytool`, `apksigner`, and `adb` were not found on PATH.
- `git status`: unavailable because this workspace has no `.git` directory; a source diff/baseline could not be established.
- Existing [Dec 8 production readiness report](VYOM_FINAL_PRODUCTION_READINESS.md) records earlier local test results and also marks remote database/RLS, two-device QA, and Android release verification as incomplete. Those earlier results are retained as prior evidence, not fresh results from this audit.

## Separate verdicts

- **Source implementation:** Substantial; the inspected Explore and chat-media safeguards are present locally.
- **Fresh local analyzer:** Not verified (stalled; interrupted with exit 1 and no diagnostics).
- **Fresh local tests:** Not verified in this pass (stalled; interrupted with exit 1). Prior report says 163/163 passed.
- **Database migration readiness:** Not ready to apply until duplicate migration history is reconciled; Dec 8 migration has not been remotely verified.
- **Remote RLS/Storage:** Not verified.
- **APK:** Artifact exists; signing/install verification not performed. No AAB found.
- **Two-device QA:** Not verified.
- **Production readiness:** **NO — keep public release blocked** until migration history, staging authorization, fresh local checks, release signing/artifact validation, and device QA are complete.

## Current source-audit update — 2026-12-10

The screen matrix below was a December 8 snapshot and several labels no longer match the current source. This update is a source review only; it does not claim that production services, RLS, or device flows were exercised.

| Area | Current source wiring | Verification boundary |
|---|---|---|
| Authentication and age gate | Supabase email/Google auth is in `lib/core/services/auth_service.dart`; `AdultOnlyRouteGate` blocks app routes until the current profile DOB is available and adult. The `20261209120000_adult_only_age_gate.sql` migration contains database-side enforcement. | Local code and tests only; production migration status and age assurance remain unverified. |
| Explore | The screen fetches live posts and wires like, save, comments, follow, and post actions to `DatabaseService`. Public feed predicates are repeated in the client helper. | Source filtering is not a substitute for production RLS verification. |
| Circles | The community and Circle screens load live posts/memberships and wire join/application/admin operations. The mobile admin sheet is a Circle-level control, not the missing centralized Admin Panel. | Country eligibility was using a hard-coded India value and failing open when user country was absent. The UI now reads the signed-in profile country, fails closed on unknown country, and blocks country-scoped joins when ineligible. The database RPC still trusts client-supplied country and coordinates, so geo scope is not a trustworthy authorization boundary until a reviewed server-side fix is staged. |
| Chats | The list loads `get_my_chat_inbox`, partner profiles and real-time updates; an individual chat resolves/creates its conversation, subscribes to messages/typing/presence, and sends text/media through Supabase. Media sends use an idempotency coordinator. | Production schema/RPC/RLS and two-user flows are not verified. |
| Voice/video calls | `CallScreen` controls a WebRTC controller; signaling uses Supabase call rows, TURN credentials come from `call-turn-credentials`, and incoming-call notification invokes its Edge Function. | Local source is present, but the last successful production inspection found the call schema/RPCs and both call functions absent. No real-device test was possible. |
| Safety and privacy | User reports persist through `TrustSafetyRepository` and optionally block the reported user; account deletion calls `delete-account`; personal-data export produces a scoped JSON export; privacy settings use profile/database APIs and Supabase MFA. | Live moderation, RLS, deletion completion, export completeness, and MFA enforcement were not exercised. |
| Vibe | The feed queries VYOM Reels/BARG/profile/like data, creates `VideoPlayerController` instances for live media, and persists likes/bookmarks/comments. It is not a static-only feed. | Requires live backend/storage and device playback QA. |
| Clearly preview-only areas | The AI chat assistant still replies from local canned logic; paid tiers explicitly say “Coming soon” and state that no payment is taken. | Do not market these as live AI or purchasable plans. |

### Local checks after the Circle eligibility fix

- `dart format --output=none --set-exit-if-changed` on the three touched Dart files: PASS, no formatting changes needed.
- Focused feed/Circle suite: `flutter test --no-pub --concurrency=1 test\\community_post_feed_filter_test.dart` — PASS, 8/8.
- `flutter analyze --no-pub` — PASS, no issues.
- The earlier full Flutter suite passed 171/171 before this focused Circle change; the focused suite covers the new behavior. This does not replace production authorization testing.

The geographic RPC trust gap remains a release blocker. See the refreshed [security and RLS report](./VYOM_SECURITY_AND_RLS_VERIFICATION.md) and [open issues](./VYOM_FINAL_OPEN_ISSUES.md).

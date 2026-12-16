# VYOM Production Release and App Audit Report

**Status:** Release APK build in progress; no APK has been verified yet.
**Scope:** Continuation audit of selected app flows and local release checks.
**Production readiness:** Not approved. Static review and local tests do not
verify deployed Supabase policies, remote services, or real-device behavior.

## App audit findings

| # | Severity | File | Lines | Vulnerability | Confidence |
|---|----------|------|-------|---------------|------------|
| 1 | 🟡 MEDIUM | [database_service.dart](lib/core/services/database_service.dart) | 928-945 | Bookmark changes could be presented as successful and cached locally even when persistence failed. Now returns failure and updates local cache only after persistence succeeds. | 9/10 |
| 2 | 🟡 MEDIUM | [vip_events_screen.dart](lib/features/community/screens/vip_events_screen.dart) | 26-72 | Event-load failures were rendered like a successful empty result. The screen now distinguishes errors and offers retry. | 9/10 |
| 3 | 🟡 MEDIUM | [vip_events_screen.dart](lib/features/community/screens/vip_events_screen.dart), [date_planner_screen.dart](lib/features/date_planner/screens/date_planner_screen.dart) | 150-168; 214-242 | Optimistic event/place saves could remain displayed after cloud persistence failed. Both flows now roll back and show an error. | 9/10 |
| 4 | ⚪ LOW | [settings_screen.dart](lib/features/settings/screens/settings_screen.dart) | 356 | A static “Black Tier • Verified” label could imply an unverified membership/verification state. Replaced with “Membership status unavailable”. | 9/10 |
| 5 | 🟡 MEDIUM | [community_events_section.dart](lib/features/community/widgets/community_events_section.dart) | 31-82, 130-142 | A second community-events surface also treated a failed request as an empty result and had no loading/error state. It now distinguishes loading, error, empty and populated states, with retry. | 9/10 |
| 6 | ⚪ LOW | [speed_dating_screen.dart](lib/features/connections/screens/speed_dating_screen.dart), [universal_search_screen.dart](lib/features/search/screens/universal_search_screen.dart), [discover_screen.dart](lib/features/discover/screens/discover_screen.dart) | 81; 44; 438 | Optional event results in these composite screens still use the best-effort fetch wrapper. If the event query fails, other content can load but those event results look absent; these surfaces do not show a dedicated partial-data warning. | 8/10 |

These are source fixes. No evidence here establishes live Supabase persistence
or a complete end-to-end audit of every app module. The workspace is not a Git
repository, so no complete diff against a clean baseline is available.

## Validation evidence

- Dart formatting check for changed Dart files: passed.
- Targeted `dart analyze` for changed Dart sources: passed with no issues.
- `flutter test --concurrency=1`: passed, 93 tests.
- The additional community-events widget change passed `dart format
  --set-exit-if-changed`. Its targeted analyzer invocation did not complete
  before being stopped while the concurrent release build was resource-bound;
  that file is not yet analyzer-verified.
- Full `flutter analyze`: completed with three warnings in other files:
  `speed_dating_screen.dart:10` (unused import),
  `secret_crush_screen.dart:7` (unused import), and
  `profile_detail_screen.dart:1277` (unused private method).
- Release APK build: the first verbose Gradle run stopped emitting output at
  `app_links:mergeReleaseResources` for over ten minutes. It was stopped and
  restarted with `flutter build apk --release --no-pub --verbose`; that retry
  is still running. Flutter assemble and AOT outputs for ARM, ARM64, and x64
  had completed in the first attempt; APK packaging, signature, metadata, size,
  and ABI verification remain pending.
- SQL/pgTAP, remote Supabase, Storage/Realtime, Metered TURN, and real-device
  checks were not run. See `VYOM_ROUND3_VERIFICATION_REPORT.md`.
- The composite event surfaces listed in finding 6 retain best-effort
  partial-data behavior; they are lower priority than the corrected dedicated
  event-list surfaces and should be addressed if explicit section-level errors
  are required.

## Remaining release gates

1. Complete the current release build and verify the resulting APK exists,
   package/version metadata, release signature, file size, and ABI contents.
2. Re-run targeted analysis for `community_events_section.dart` and the
   sequential Flutter tests after the release build completes.
3. Resolve the duplicate `202612030001` migration versions only after all
   target environments' applied migration histories are reconciled.
4. Obtain product approval for the shared 10 MB `photos` bucket cap on reels
   and define a `verification-docs` size limit.
5. Run SQL/pgTAP and Storage/Realtime authorization tests against a disposable
   local environment, then stage with two-account block/access tests.
6. Complete Android device QA for calls, notifications, permissions,
   backgrounding, network changes, and signed-media refresh/block behavior.
7. Confirm remote TURN rotation scheduling and deployed Storage/Realtime
   configuration through the approved operator process.

Previously issued signed media URLs are bearer URLs and may remain usable
until expiration; no instant revocation is claimed. A successful local APK
build would not, by itself, establish production readiness.

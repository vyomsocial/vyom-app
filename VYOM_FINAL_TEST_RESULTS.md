# VYOM — Final Test Results

## Current safety-remediation run — 2026-12-09

| Command | Result | Evidence |
|---|---|---|
| `flutter pub get` | PASS, exit 0 | Dependencies resolved; no dependency upgrades requested. |
| Latest `flutter build apk --release --no-pub` | PASS, exit 0 | Flutter reported a 107.0 MB APK after 4569.5 seconds. `apksigner` v2 verification passed; package/version and fresh file timestamp confirmed. See [`VYOM_FINAL_RELEASE_BLOCKERS.md`](./VYOM_FINAL_RELEASE_BLOCKERS.md) for exact artifact hash and remaining gates. |
| `dart format --output=none --set-exit-if-changed` on the 14 changed Dart files | PASS, exit 0 | `Formatted 14 files (0 changed)`. |
| `flutter test --no-pub --concurrency=1 test/adult_eligibility_test.dart` | PASS, exit 0 | 3/3 tests. |
| `flutter test --no-pub --concurrency=1 test/batch1_batch2_regression_test.dart` | PASS, exit 0 | 7/7 tests. |
| `flutter test --no-pub --concurrency=1 test/profile_media_detail_test.dart` | PASS, exit 0 | 1/1 test after adding a test-only adult-eligibility override to the route fixture. |
| First full `flutter test --no-pub --concurrency=1` | FAIL, exit 1 | 166 passed; 1 failed (`profile_media_detail_test` used auth override without eligibility). Test seam corrected. |
| Final full `flutter test --no-pub --concurrency=1` | PASS, exit 0 | 167 passed, 0 failed; runner time 6m30s. |
| `flutter analyze --no-pub` | NOT VERIFIED, interrupted, exit 1 | After exactly 5:01, only `Analyzing Vyom...`; no diagnostics. Process CPU about 3.6 seconds. |
| Targeted `dart analyze` (edited Dart files) | NOT VERIFIED, interrupted, exit 1 | After 3:03, file list printed but no diagnostics/results; process CPU about 10 seconds. |
| pgTAP [`adult_only_age_gate.test.sql`](./supabase/tests/adult_only_age_gate.test.sql) | NOT RUN | No `psql`/Supabase CLI in the environment. Docker was not used. |
| Earlier `flutter build apk --release --no-pub` attempt | NOT BUILT; interrupted, exit 1 after 30:13 | Historical attempt before the latest successful build; Gradle/AOT remained active. |
| Earlier arm64-only release attempt | NOT BUILT; interrupted, exit 1 after 19:57 | Historical attempt before the latest successful build; Gradle/AOT remained active. |

The full-suite result is evidence for local Flutter tests only. It is not proof of Postgres RLS, Storage policy, remote behavior, age assurance, two-device QA, or legal/platform compliance.

Those earlier attempts did not produce an APK; the later 2026-12-09 build superseded them and produced a signed local APK. The APK has not been installed on a physical device or uploaded/distributed. Release command status and remaining blockers are maintained in [`VYOM_FINAL_RELEASE_BLOCKERS.md`](./VYOM_FINAL_RELEASE_BLOCKERS.md).

Date: 2026-12-09. Commands were run sequentially; no parallel Flutter/Dart test processes were used.

| Command | Result | Evidence |
|---|---|---|
| `flutter pub get` | PASS, exit 0 | Completed in about 53 seconds; dependencies resolved. |
| Targeted `dart format --output=none --set-exit-if-changed …` | PASS, exit 0 | 13 modified Dart files checked; 0 changed on final check. |
| Targeted `dart analyze …` | BLOCKED, exit 1 after interrupt | No diagnostics; remained at “Analyzing …” for 120 seconds. A smaller two-file run also produced no diagnostics and was interrupted after 60 seconds. |
| `flutter analyze --no-pub` | BLOCKED, exit 1 after interrupt | The latest attempt remained at `Analyzing Vyom...` for about 3 minutes with active Dart processes and no diagnostics; interrupted. Not a pass. An earlier 120-second attempt also stalled. |
| `flutter test --no-pub --concurrency=1 test/community_post_feed_filter_test.dart` | PASS, exit 0 | 6 passed. An earlier cold run stalled at loading and was interrupted; the subsequent run completed. |
| `flutter test --no-pub --concurrency=1 test/chat_media_send_coordinator_test.dart` | PASS, exit 0 | 5 passed, including commit/response-loss retry, same-key concurrent retry, and retained object on failure. |
| `flutter test --no-pub --concurrency=1 test/chat_document_bytes_test.dart` | PASS, exit 0 | 6 passed, including bytes, path fallback, missing file/data, oversize, and cancellation. |
| `flutter test --no-pub --concurrency=1 test/storage_media_service_test.dart` | PASS, exit 0 | Current suite: 9 passed, including PDF signature/mismatch, oversize rejection, and existing private-reference behavior. |
| `flutter test --no-pub --concurrency=1 test/explore_post_and_chat_media_final_test.dart` | PASS, exit 0 | 2 passed after fixing a nullable `FilePickerResult` access found by the first compile attempt. |
| `flutter test --no-pub --concurrency=1 test/batch_c_social_features_test.dart` | PASS, exit 0 | 2 passed. |
| `flutter test --no-pub --concurrency=1` | PASS, exit 0 | Current post-remediation/post-splash full suite: 163 passed, 0 failed; runner-reported elapsed time 3m55s. Earlier pre-splash baseline was 162 passed. |
| pgTAP visibility/idempotency tests | NOT RUN | `psql` and `supabase` CLIs are absent. Docker was not used. |

The analyzer stall is an environment/tooling limitation, not evidence of analyzer success. The screen test and full Flutter tests did compile and exercise the changed Dart sources. SQL tests are authored but neither executed nor represented as remote verification.

## Additional verification after the splash redesign

| Command | Result | Evidence |
|---|---|---|
| Final targeted `dart format --output=none --set-exit-if-changed` (18 modified Dart files) | PASS, exit 0 | 18 files checked; 0 changed. |
| `dart format lib/features/auth/screens/splash_screen.dart test/cosmic_splash_screen_test.dart` | PASS, exit 0 | Formatter completed; 1 file was formatted on the first run, then a clean formatting run completed. |
| `flutter test --no-pub --concurrency=1 test/cosmic_splash_screen_test.dart` | PASS, exit 0 | 3 passed: bundled asset load/original logo/tagline, phone-size and text-scale layout, and signed-out routing. |
| `flutter test --no-pub --concurrency=1 test/storage_media_service_test.dart` | PASS, exit 0 | 9 passed, including oversized document rejection. The first run exposed a test compile error (missing `StorageMediaService.` qualifier); it was corrected and the rerun passed. |
| `flutter analyze --no-pub` | BLOCKED, exit 1 after interruption | At about 3 minutes, output remained `Analyzing Vyom...`; Dart processes were active with modest CPU use and no diagnostics. Interrupted, not passed. |
| Full `flutter test --no-pub --concurrency=1` after splash changes | PASS, exit 0 | 163 passed, 0 failed; runner time 3m55s. |

The earlier 162/162 full-suite result predates the splash redesign and is superseded by the current 163/163 result above.

The first post-redesign full-suite run completed with 161 passed and 2 failed (exit 1). Both failures were stale splash expectations in `ecosystem_widgets_test.dart` and `widget_test.dart` (old text-only logo/tagline and old background color); those tests were updated, and their suites then passed 16/16 and 3/3. The second full serial run after those updates passed all 163 tests.

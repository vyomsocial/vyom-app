# VYOM — Automated Test & Build Results

**Verification Date:** December 7, 2026  
**Source Modification:** None during re-audit.

| Check | Exact Command | Status | Actual Output Summary |
|---|---|---|---|
| **Dart Formatting** | `dart format --output=none --set-exit-if-changed lib test` | **PASS** | `Formatted 226 files (0 changed) in 6.75 seconds.` (Exit code `0`) |
| **Dart Static Analysis (`lib`)** | `dart analyze lib` | **PASS** | `Analyzing lib... No issues found!` (Exit code `0`) |
| **Dart Static Analysis (`test`)** | `dart analyze test` | **PASS** | `Analyzing test... No issues found!` (Exit code `0`) |
| **Flutter Test Suite** | `flutter test --no-pub --concurrency=1` | **PASS** | `03:06 +100: All tests passed!` (`100` passed, `0` failed; Exit code `0`) |
| **Android Release APK Build** | `flutter build apk --release` | **PASS** | `√ Built build\app\outputs\flutter-apk\app-release.apk (102.1MB)` (Exit code `0`) |
| **pgTAP Database Tests** | `supabase test db` (`chat_authorization.test.sql`, `batch2_authorization.test.sql`) | **NOT RUN** | `psql`, `supabase`, and `docker` are not installed on this Windows host. |
| **Deno Edge Function Checks** | `deno check` / `deno test` | **NOT RUN** | `deno` is not installed on this Windows host. |
| **APK Cert Inspection** | `keytool -printcert -jarfile ...` | **NOT RUN** | `keytool` is not on system `PATH`. |

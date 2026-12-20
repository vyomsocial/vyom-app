# VYOM Test & Verification Results

**Date:** 2026-12-20  
**Branch:** `fix/notification-and-support-routing`

## 1. Automated Commands Executed & Verified

| Check | Command | Exit Code | Result Summary | Log File |
|---|---|---|---|---|
| Flutter pub get | `flutter pub get` | `0` | **PASS** — dependencies resolved | — |
| Dart format check | `dart format --output=none --set-exit-if-changed lib test` | `0` | **PASS** — `Formatted 319 files (0 changed) in 87.65 seconds.` | — |
| Dart static analysis | `dart analyze lib test` | `2` | **0 errors**, **86 warnings** (85 in `step17_review_submit_screen.dart`, 1 unused import in `vyom_swipe_matches_screen.dart` since removed), **12 infos** | [dart_analyze.log](file:///c:/Users/Administrator/Desktop/Vyom/docs/test-results/dart_analyze.log) |
| Full Flutter test suite (baseline) | `flutter test --no-pub` | `1` | **258 passed, 5 failed** (0 skipped). All 5 failures traced to eager `InAppPurchase.instance` / `Supabase.instance` in `BillingService` & stale `subscription_tiers_screen_test.dart` | [flutter_test.log](file:///c:/Users/Administrator/Desktop/Vyom/docs/test-results/flutter_test.log) |
| Fixed billing & security tests (post-edit) | `flutter test --no-pub test\batch_a_security_test.dart test\batch_e_billing_test.dart test\subscription_tiers_screen_test.dart test\ui_ux_remediation_test.dart` | `0` | **PASS** — **17 passed, 0 failed** (`All tests passed!`) | — |
| Admin Panel unit tests | `Push-Location admin_panel; npm.cmd test` | `0` | **PASS** — 5/5 tests passed (`src/lib/adminMutation.test.mjs`) | — |
| Admin Panel production build | `Push-Location admin_panel; npm.cmd run build` | `0` | **PASS** — Next.js 15.5.29 compiled, linted, typechecked, and generated all 6 routes | — |

## 2. Blocked / Unavailable Test Suites

- **pgTAP SQL tests (`supabase/tests/*.test.sql`):** `BLOCKED` locally — `supabase` CLI and `psql` are not installed in PATH, and `npx` PowerShell wrapper is blocked by ExecutionPolicy (`npx.cmd` works for Node tools).
- **Edge Function Deno checks (`deno check` / `deno test`):** `BLOCKED` locally — `deno` is not installed in PATH.
- **Physical two-device calling & FCM tests:** `REQUIRES DEVICE TEST` — `adb` / two physical Android devices unavailable; `call_push_tokens` (0 rows) and `turn_credential_cache` (0 rows) in live DB.

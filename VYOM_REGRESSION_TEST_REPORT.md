# VYOM Regression Test Report

## 1. Automated Verification Commands Executed

| Command | Status | Result / Notes |
| :--- | :--- | :--- |
| `dart format --output=none --set-exit-if-changed .` | **PASSED** (exit code `0`) | `Formatted 251 files (0 changed) in 29.45 seconds.` |
| `node --test supabase/functions/delete-account/account_deletion.test.mjs supabase/functions/_shared/security.test.mjs` | **PASSED** (exit code `0`) | `6/6` passed (`pass 6, fail 0, skipped 0` in `7853.56ms`). |
| Geoapify live API check (`api.geoapify.com/v2/places`) | **PASSED** (exit code `0`) | Returned live nearby cafes for key `3c1815c9f52c4fce93899764340b6cc4`. |
| `flutter analyze --no-pub` / `dart analyze lib/ test/` | **BLOCKED (Timeout)** | Timed out after 180s / 120s in this Windows CLI environment. |
| `flutter test --no-pub --concurrency=1` | **BLOCKED (Timeout)** | Timed out after 120s during Dart test compilation in this Windows CLI environment. |
| Deno & pgTAP tests | **BLOCKED (Unavailable)** | Remote staging PostgreSQL / pgTAP tooling not connected. |

## 2. Preserved Fixes Verified
- `FCM-01`, `SEC-01`, `AUTH-01`, `STOR-01`, `P1-09`, `RLS-02`, `RLS-03`, `RLS-04`, `EDGE-01`, `EDGE-02`, `P1-19`, and Free-only billing remain intact.
- Zero `service_role` / private keys or `print()` calls in `lib/`.

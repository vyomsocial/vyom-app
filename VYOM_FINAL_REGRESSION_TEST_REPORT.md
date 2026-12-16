# VYOM — Final Regression Test Report

**Verification Date:** December 7, 2026  
**Status:** **`FIXED AND VERIFIED`** (All local automated suites passing; no source changes made in this pass)

| Command | Exit Code | Counts & Output |
|---|---|---|
| `dart format --output=none --set-exit-if-changed .` | `0` | 251 files checked, 0 changed |
| `flutter analyze` | `0` | `No issues found!` |
| `flutter test --no-pub --concurrency=1` | `0` | **138 passed, 0 failed, 0 skipped** |
| `node --test supabase/functions/delete-account/account_deletion.test.mjs supabase/functions/_shared/security.test.mjs` | `0` | **6 passed, 0 failed** |
| `flutter build apk --release -v` | `0` | `app-release.apk` (`108,240,115` bytes) |
| `apksigner verify --verbose --print-certs` | `0` | `Verifies` (v2 scheme, `CN=VYOM`, RSA 2048) |
| `adb -s RZ8M30YBTQB install & am start` | `0` | `Success`, PID `22609`, 0 `AndroidRuntime:E`/`flutter:E` |

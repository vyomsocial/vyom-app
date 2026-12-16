# VYOM — Remediation Baseline Report

**Baseline Date:** December 7, 2026  
**Workspace:** `c:\Users\Administrator\Desktop\Vyom`  

## 1. Environment & Tooling
- **Git Status:** `.git` directory is not present (`Test-Path .git` = `False`). No version control diff is available locally; all edits must be tracked carefully in reports and verified by tests.
- **Flutter / Dart:** Flutter `3.47.0` (channel `stable`), Dart `3.13.0`.
- **Node.js:** `v24.19.0`.
- **Supabase / PostgreSQL / Deno / Keytool:** Not installed locally (`psql`, `supabase`, `deno`, `keytool` unavailable). No local or staging database connection is available.
- **Baseline Local Test Suite:**
  - `dart format --output=none --set-exit-if-changed .` — exit `0` (246 files, 0 changed).
  - `flutter analyze` — exit `0` (`No issues found!`).
  - `flutter test --no-pub --concurrency=1` — exit `0` (**126 passed, 0 failed, 0 skipped**).
  - `node --test supabase/functions/delete-account/account_deletion.test.mjs` — exit `0` (**3 passed, 0 failed**).

## 2. Confirmed Open Findings Against Current Source
- **P0 (1):** `P0-03` (Google Play Billing SDK absent; `verify-play-purchase` returns `503` stub).
- **P1 (7):** `SEC-01`, `P1-09`, `P1-10`, `RLS-02`, `RLS-03`, `RLS-04`, `P1-11`.
- **P2 (10):** `EDGE-01`, `EDGE-02`, `AUTH-01`, `AUTH-02`, `SEC-02`, `FCM-01`, `STOR-01`, `P1-19`, `UI-01`, `TEST-01`.
- **P3 (4):** `AUTH-03`, `UI-02`, `PERF-02`, `ANDROID-01`.

## 3. Previously Fixed Issues Preserved
`P0-01`, `P0-02`, `P1-01`, `P1-02`, `P1-03`, `P1-04`, `P1-05`–`P1-08`, `P1-13`–`P1-18`, `SQL-01`, `SQL-02`, `P2-07`, `NEW-01`, `NEW-02`, `NEW-04`, and `discoverable_profiles_v2` `security_invoker`.

## 4. Findings Requiring External Configuration or Runtime Verification
- Remote `supabase_migrations.schema_migrations` check for `202612030001` (`P1-10`).
- Staging PostgreSQL pgTAP execution (`chat_authorization.test.sql`, `batch2_authorization.test.sql`).
- Deno Edge Function integration & Play Console / service-account credentials (`P0-03`).
- Two-device physical Android QA (WebRTC, FCM, OAuth, R8 APK).

## 5. Proposed Execution Order
1. Batch A (`SEC-01`, `P1-09`, `RLS-02`, `RLS-03`, `RLS-04`, `AUTH-01`, `P1-10`)
2. Batch B (`EDGE-01`, `EDGE-02`)
3. Batch C (`FCM-01`, `P1-19`, `STOR-01`)
4. Batch D (`AUTH-02`, `SEC-02`, `AUTH-03`)
5. Batch E (`P0-03` Billing Release Decision)
6. Batch F (`UI-01`, `PERF-02`, `P1-11`)
7. Batch G (`ANDROID-01`, `UI-02`, R8 verification) & Final Regression Audit

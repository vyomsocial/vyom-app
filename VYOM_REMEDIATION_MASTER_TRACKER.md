# VYOM — Remediation Master Tracker (Final)

**Updated:** December 7, 2026  

| ID | Batch | Severity | Description | Source | Automated Test | Staging DB/Backend | Physical Device | Overall Status |
|---|---|---|---|---|---|---|---|---|
| `SEC-01` | A | P1 | Remove hardcoded Google Places API key | FIXED | TESTED | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `P1-09` | A | P1 | Permissive owner `DELETE` policy for `photos` bucket | FIXED | N/A (pgTAP) | BLOCKED | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `RLS-02` | A | P1 | Require `cm.status = 'active'` in `community_messages` | FIXED | N/A (pgTAP) | BLOCKED | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `RLS-03` | A | P1 | Privacy/suspension/incognito in `stories_select_active` | FIXED | N/A (pgTAP) | BLOCKED | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `RLS-04` | A | P1 | `vyom_can_message_user_v1` in `vyom_chat_media_select_v1` | FIXED | N/A (pgTAP) | BLOCKED | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `AUTH-01` | A | P2 | Clear singleton caches on sign-out / account switch | FIXED | TESTED | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `P1-10` | A | P1 | Reconcile duplicate `202612030001` migration prefix | BLOCKED | N/A | BLOCKED | N/A | **BLOCKED** |
| `EDGE-01` | B | P2 | Restrict CORS, body limits, per-user rate limits | FIXED | TESTED (Node) | BLOCKED (Deno/DB) | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `EDGE-02` | B | P2 | Gemini `x-goog-api-key` header & XML escaping | FIXED | TESTED (Node) | BLOCKED (Deno) | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `FCM-01` | C | P2 | Cold-start FCM unregister, ownership & epoch race fix | FIXED | TESTED (138/138) | BLOCKED | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `P1-19` | C | P2 | Scoped `MainShell` unread listener & timer disposal | FIXED | PARTIAL | N/A | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `STOR-01` | C | P2 | Legacy `chat_<uid>_*` deletion & `chat-media` owner parse | FIXED | TESTED (Node+Dart) | BLOCKED | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `AUTH-02` | D | P2 | Handle `response.session == null` in `Step01AccountSetupScreen` | FIXED | PARTIAL | N/A | NOT VERIFIED | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `SEC-02` | D | P2 | Suppress release `debugPrint` & mask bootstrap error | FIXED | TESTED (`AppLogger`) | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `AUTH-03` | D | P3 | Centralize password validator & document App Links | FIXED | TESTED | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `P0-03` | E | P0 | Free-Only Release (Option B); Play Billing Option A deferred | FIXED (Opt B) | TESTED | BLOCKED (Opt A) | NOT VERIFIED | **DEFERRED (Paid) / FIXED (Free-Only)** |
| `UI-01` | F | P2 | Replace hardcoded `Colors.white`/`Colors.black` (573 left) | PARTIAL | PARTIAL | N/A | NOT VERIFIED | **PARTIAL / OPEN** |
| `PERF-02` | F | P3 | Replace 20 silent `catch (_) {}` blocks in `DatabaseService` | FIXED | PARTIAL | N/A | N/A | **FIXED IN SOURCE** |
| `P1-11` | F | P1 | `DatabaseService` monolith (2/9 domains extracted) | PARTIAL | TESTED (2 domains) | N/A | N/A | **PARTIAL** |
| `TEST-01` | A–C | P2 | Extend pgTAP (`batch2_authorization.test.sql` -> 25 assertions) | FIXED | N/A | BLOCKED | N/A | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** |
| `ANDROID-01` | G | P3 | Remove obsolete Gradle template `TODO` | FIXED | TESTED | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |
| `UI-02` | G | P3 | Subtle Made in India branding (`SplashScreen` & `SettingsScreen`) | FIXED | TESTED | N/A | NOT VERIFIED | **FIXED AND VERIFIED (Local)** |

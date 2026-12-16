# VYOM — Current Remediation Baseline

**Baseline Date:** December 7, 2026  
**Workspace:** `c:\Users\Administrator\Desktop\Vyom` (no `.git` directory)

---

## 1. Completed & Source-Verified Prior Work (Do Not Reimplement)

| ID | Original Problem | Current Source & Test Evidence | Status |
|---|---|---|---|
| `P0-01` | `community_join_requests` self-approval | `202612061001` + `202612061002` + `batch2_authorization.test.sql` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `P0-02` | Unbounded `fetchDiscoverProfiles()` | `database_service.dart:96-185` (`limit: 20, offset: 0`, `.range()`), `202612061001:471`, `batch1_batch2_regression_test.dart` | **FIXED AND VERIFIED** |
| `P1-01` | Demo bypass & unguarded routes | `welcome_screen.dart:295-310`, `app_routes.dart:79-125`, `batch1_batch2_regression_test.dart` | **FIXED AND VERIFIED** |
| `P1-03` | Incomplete password recovery | `auth_service.dart:72-88,183-189`, `reset_password_screen.dart`, `splash_screen.dart:140-147` | **FIXED AND VERIFIED** |
| `P1-05` | `community_join_requests` `INSERT` forgery | `202612061001:7-30` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `P1-06` | `user_follows` `UPDATE` & block bypass | `202612061001:69-115` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `P1-07` | `nearby_*` RPCs missing auth/block/privacy | `202612061001:207-395` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `P1-08` | Advisory locks in `vyom_can_message_user_v1` | `202612061001:119-203` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `SQL-01`, `SQL-02` | `'cancelled'` mismatch & pgTAP fixtures | `202612061002`, `batch2_authorization.test.sql` | **FIXED IN SOURCE, RUNTIME VERIFICATION PENDING** |
| `P1-13` | Dead Terms/Privacy links | `step01_account_setup_screen.dart:388-402`, `ui_ux_remediation_test.dart` | **FIXED AND VERIFIED** |
| `P1-14`, `NEW-01` | `TextEditingController` leaks | `vibe_screen.dart:944`, `step11_photos_screen.dart:380`, `profile_screen.dart:323-370` | **FIXED AND VERIFIED** |
| `P1-15` | Swallowed exceptions | `profile_screen.dart`, `vibe_screen.dart`, `community_screen.dart`, `vyom_ai_screen.dart`, `double_date_screen.dart`, `mystery_match_screen.dart`, `main_shell.dart` | **FIXED AND VERIFIED** |
| `NEW-02` | Missing `mounted` checks | `selfie_verification_screen.dart`, `create_post_screen.dart`, `travel_mode_screen.dart`, `step11_photos_screen.dart`, `profile_screen.dart`, `vibe_screen.dart` | **FIXED AND VERIFIED** |
| `NEW-03`, `P2-17` | Hardcoded dark-mode colors | Fixed across 16 screens/widgets + `help_center_screen.dart` | **FIXED AND VERIFIED** |
| `Cosmic Splash` | Pure-code cosmic splash | `splash_screen.dart`, `widgets/cosmic_splash/*`, `cosmic_splash_screen_test.dart` (3/3 pass) | **FIXED AND VERIFIED** |
| `barg_profiles` | Realtime updates & `forceRefresh` | `database_service.dart:3084-3114`, `discover_screen.dart`, `explore_screen.dart`, `vibe_screen.dart` | **FIXED AND VERIFIED** |

---

## 2. Still-Open Findings by Batch

- **Batch A (Critical Security & Data Protection):**
  - `P1-02`: Plaintext `SharedPreferences` session storage (`auth_service.dart`, `flutter_secure_storage` unused).
  - `P2-07`: Android `allowBackup` defaults to `true` (`AndroidManifest.xml:24-27`).
  - `P1-09`: Owner delete blocked on legacy private profile photos (`202612060001:825-837`).
  - `P1-10`: Duplicate migration `202612030001` (**BLOCKED BY EXTERNAL CONFIGURATION** — remote `schema_migrations` unavailable).
  - `P2-01` (`discoverable_profiles_v2` `security_invoker`), `P2-02`–`P2-06`, `P2-08`, `P2-09`, `P2-14`–`P2-16`.
- **Batch B (WebRTC Calling & FCM Reliability):**
  - `P1-16` (`vyom_start_call_v1` lock + client debounce), `P1-17` (FCM token reassignment & logout cleanup), `P1-18` (notification tap stack/cold-start), `P2-20`–`P2-25` (WebRTC timers, Bluetooth, ICE restart, early fail, `CallForegroundService.onTaskRemoved`, missed/failed dismiss push).
- **Batch C (Core Social Features):** Stories creation/24h expiry, Community realtime group chat, Messaging camera/voice/video/document attachments.
- **Batch D (Privacy, Help Center & Cloud Features):** `NEW-04` (`support_tickets` backend; FAQ search already fixed), `P2-19` (cloud-synced Travel Mode), `P2-10` (AI consent hydration), `P2-11` (scoped GDPR export), `P3-07` (Read Receipts, 2FA, username availability).
- **Batch E (Billing):** `P0-03` (Google Play Billing or clean free-release UI removal), `settings_screen.dart:356`.
- **Batch F (Performance & Architecture):** `P1-19` (filtered Realtime `messages` & 60s poll), `P2-26` (Vibe pagination, offline indicator; `ChatsScreen` `SliverList` & `VyomNetworkImage` already done), `P1-11`/`P1-12` (`DatabaseService` split), `P3-08` (logging guards).
- **Batch G (Android Release Hardening):** `P1-04` (R8/ProGuard), `P2-12` / `P3-03` (`usesCleartextTraffic="false"` & App Links), `P3-09` (`README.md`).

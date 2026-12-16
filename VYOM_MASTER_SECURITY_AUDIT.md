# VYOM — Master Security Audit

**Audit Date:** December 6, 2026  
**Scope:** Full-stack read-only security & reliability verification after Batch 1 (Auth), Batch 2 (Database/RLS & Discover Pagination), and SQL-01/SQL-02 fixes.

---

## 1. Project Inventory

| Category | Count / Details |
|---|---|
| **Flutter Application Source (`lib/`)** | **202** `.dart` files |
| **Flutter Test Suite (`test/`)** | **24** `.dart` files (**100** test cases executed) |
| **SQL Migrations (`supabase/migrations/`)** | **38** `.sql` files |
| **SQL pgTAP Suites (`supabase/tests/`)** | **2** `.sql` files (`chat_authorization.test.sql`: 87 assertions; `batch2_authorization.test.sql`: 12 assertions) |
| **Edge Functions (`supabase/functions/`)** | **4** (`ai-wingman`, `call-turn-credentials`, `delete-account`, `send-incoming-call-notification`) |
| **Android Native Kotlin (`android/app/src/main/kotlin/`)** | **2** (`MainActivity.kt`, `CallForegroundService.kt`) |

---

## 2. Previously Reported Issues Verified Fixed (8 Findings + SQL-01/02)

1. **`P0-01` (Community Join Request Self-Approval):** Fixed in `202612061001` + `202612061002` (`community_join_requests_applicant_cancel` dropped; `community_join_requests_admin_update` enforces active `admin`/`owner`/`moderator` role in both `USING` and `WITH CHECK` with `status IN ('pending', 'accepted', 'rejected')`). *(pgTAP execution pending staging DB.)*
2. **`P0-02` (Unbounded `fetchDiscoverProfiles()`):** Fixed in `lib/core/services/database_service.dart:96-185` (`limit: 20, offset: 0` clamped `1..50`, deterministic `.order('created_at', ascending: false).order('id', ascending: false).range(...)`) + `profiles_created_at_id_desc_idx` in `202612061001`.
3. **`P1-01` (Demo Auth Bypass & Unguarded Routes):** Fixed in `lib/features/auth/screens/welcome_screen.dart:295-310` (`if (kDebugMode)`) and `lib/core/routes/app_routes.dart:79-125` (auth route guards, no redirect loops).
4. **`P1-03` (Incomplete Password Recovery Flow):** Fixed in `lib/core/services/auth_service.dart:72-88,183-189`, `lib/features/auth/screens/splash_screen.dart:140-147`, `lib/core/routes/route_names.dart:6`, and `lib/features/auth/screens/reset_password_screen.dart`.
5. **`P1-05` (`community_join_requests` `INSERT` Status Forgery):** Fixed in `202612061001:7-30` (`status = 'pending'` enforced).
6. **`P1-06` (`user_follows` `UPDATE` & Block/Privacy Bypass):** Fixed in `202612061001:69-115` (`REVOKE UPDATE`, dropped `user_follows_update_own`, block & private-profile `INSERT` checks).
7. **`P1-07` (`nearby_*` RPCs Missing Auth/Block/Privacy Filters):** Fixed in `202612061001:207-395`.
8. **`P1-08` (Advisory Locks in `SELECT`-Path `vyom_can_message_user_v1`):** Fixed in `202612061001:119-203` (removed from `vyom_can_message_user_v1`; preserved in `vyom_get_or_create_conversation`).
9. **`SQL-01` & `SQL-02`:** Fixed in `202612061002_fix_community_join_requests_policies.sql` and `supabase/tests/batch2_authorization.test.sql` (12 assertions).

*(Note: `P2-01` `discoverable_profiles_v2` was partially fixed by adding bidirectional block filtering in `202612061001:397-468`, though `WITH (security_invoker = true)` remains omitted.)*

---

## 3. Remaining Confirmed Vulnerabilities & Defects

### Remaining P0 — Critical (1)
- **`P0-03`:** Subscriptions & Paywall stubbed (`"Coming Soon"` in `paywall_screen.dart:83-118`, `subscription_tiers_screen.dart:35,47,86,191-202`; no Google Play Billing SDK).

### Remaining P1 — High (13)
- **`P1-02`:** Plaintext `SharedPreferences` session storage (`auth_service.dart:61-69`; `flutter_secure_storage` unused).
- **`P1-04`:** R8/ProGuard minification & obfuscation disabled (`android/app/build.gradle.kts:78-84`).
- **`P1-09`:** Owners cannot delete legacy private profile photos (`202612060001:825-837`).
- **`P1-10`:** Duplicate migration version prefix `202612030001` (requires remote `schema_migrations` reconciliation).
- **`P1-11` & `P1-12`:** No structured state management; 4,904-line `DatabaseService` god-object.
- **`P1-13`:** Dead `onLinkTap: () {}` Terms/Privacy links (`step01_account_setup_screen.dart:388-402`).
- **`P1-14`:** `TextEditingController` memory leak in `VibeScreen._openCommentsSheet()` (`vibe_screen.dart:943-944`).
- **`P1-15`:** Silently swallowed exceptions & missing error states across 7 screens (`profile_screen.dart:176`, `vibe_screen.dart:650-655`, `community_screen.dart:184`, `vyom_ai_screen.dart:114`, `double_date_screen.dart:47`, `mystery_match_screen.dart:52`, `main_shell.dart:364`).
- **`P1-16`:** Duplicate/simultaneous call race (`vyom_start_call_v1` in `20261205161600:739-831` omitted `pg_advisory_xact_lock`; no tap debounce in `individual_chat_screen.dart:219-283`).
- **`P1-17`:** FCM token multi-account collision & offline logout leak (`202612050003:224-235`, `call_push_notification_service.dart:250-264`, `auth_service.dart:143-149`).
- **`P1-18`:** Notification tap stack wipe & cold-start race (`call_push_notification_service.dart:218-231`, `main_shell.dart:185`).
- **`P1-19`:** Unfiltered Realtime `messages` listeners & redundant 60s polling / resume refetches (`main_shell.dart:355-363`, `database_service.dart:1581-1595`, `chats_screen.dart:47-57`, `vibe_screen.dart:231-234`).

### Remaining P2 — Medium (26) & P3 — Low (9)
- **P2 (26):** `P2-01` (partial `security_invoker = true` on `discoverable_profiles_v2`), `P2-02` (`delete_conversation_messages_v1` / `set_conversation_auto_delete_v1` missing block checks), `P2-03` (`calls_read_participant` block check), `P2-04` (private post/reel media in `photos` bucket), `P2-05` (`verification-docs` size limit), `P2-06` (legacy `chat/chat_<uid>_*` paths), `P2-07` (`allowBackup="false"`), `P2-08` (clear `SharedPreferences` on logout/delete), `P2-09` (auth error normalization), `P2-10` (AI consent hydration), `P2-11` (unencrypted Downloads JSON export), `P2-12` (Verified App Links), `P2-13` (`apply_to_community_v1` client-supplied geo), `P2-14` (`ai-wingman` prompt injection, rate limit, `x-goog-api-key` header), `P2-15` (`send-incoming-call-notification` `dismiss` rate limit), `P2-16` (`delete-account` / `call-turn-credentials` rate limits & CORS), `P2-17` (`subscription_tiers_screen.dart` dark mode), `P2-18` (`step15` legal summary & duplicate onboarding routes), `P2-19` (local-only `TravelModeScreen`), `P2-20`–`P2-25` (WebRTC/FCM medium issues), `P2-26` (chat `shrinkWrap`, Vibe pagination, 9 raw `Image.network` calls, `MainShell` `IndexedStack`, no `connectivity_plus`, missing client throttling).
- **P3 (9):** `P3-01`–`P3-09` (`vyom_private_profile_media_objects` cascade FK, `vyom_haversine_km` `search_path`, `usesCleartextTraffic="false"` & Gradle/AGP/Kotlin warnings, `RTCVideoRenderer` async dispose, carrier audio-focus, FCM `response.body?.cancel()`, UI stubs/dead `MockRepository`, 289 `print`/`debugPrint` calls, outdated `README.md`).

---

## 4. False Positives & New Vulnerabilities
- **False Positives:** **0** (all previously reported issues were verified against actual source lines).
- **New Vulnerabilities Discovered:** **0** beyond `SQL-01` and `SQL-02` (both already fixed prior to this master verification).

---

## 5. Critical Unverified Areas
1. **PostgreSQL / pgTAP Execution:** `chat_authorization.test.sql` (87 assertions) and `batch2_authorization.test.sql` (12 assertions) have not been executed against a live database.
2. **Remote Supabase Objects Outside Migrations:** `profiles`, `conversations`, `messages`, `communities`, `vyom_reels`, `is_current_member_active()`, `is_active_discoverable_auth_profile()`, `is_community_member()`, `admin_has_permission()`.
3. **Deno Edge Function Runtime Checks:** `deno` is not installed locally.
4. **Physical-Device WebRTC, FCM & Release APK Testing:** Two-device audio/video, Metered TURN NAT traversal, Wi-Fi ↔ cellular handoff, Bluetooth routing, background FCM wakeup, and `keytool` cert inspection.

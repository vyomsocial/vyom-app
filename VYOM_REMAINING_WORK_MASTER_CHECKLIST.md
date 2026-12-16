# VYOM — Remaining Work Master Checklist & Final Verdict

**Re-Audit Date:** December 7, 2026  
**Overall Verdict:** **`NOT READY — High-risk issues remain.`**

---

## 1. Priority-Ordered Production Blockers & Remaining Work

### Priority 1 — Remaining P0 & High-Risk Security/Stability Blockers
1. **`P0-03` (Billing / Paywall):** Integrate Google Play Billing + server-side receipt verification, or remove/hide commercial subscription pricing/upgrade UI for initial free launch.
2. **`P1-02` + `P2-07` (Session Security):** Wire `FlutterSecureStorage` into `AuthService.initialize()` (`Supabase.initialize` `localStorage`) with legacy migration, and set `android:allowBackup="false"`.
3. **`P1-10` + pgTAP Verification:** Reconcile duplicate migration `202612030001` against remote `schema_migrations`, apply `202612061001` + `202612061002` to staging, and execute `chat_authorization.test.sql` (87 assertions) + `batch2_authorization.test.sql` (12 assertions).
4. **`P1-16` (Duplicate Call Race):** Restore `vyom_lock_user_pair_v1` inside `vyom_start_call_v1` and add tap debounce in `IndividualChatScreen._startCall()`.
5. **`P1-17` + `P1-18` (FCM Multi-Account & Tap Navigation):** Call `FirebaseMessaging.instance.deleteToken()` on logout, allow device-token reassignment in `vyom_register_call_push_token_v1`, fix `_handleCallTap()` stack wipe and cold-start race.
6. **`P1-04` (Android Release Hardening):** Enable R8/ProGuard (`isMinifyEnabled = true`, `isShrinkResources = true`) with tested keep rules for WebRTC/Firebase/Supabase.
7. **`P1-09` (Storage Owner Delete):** Fix `vyom_photos_media_delete_guard_v1` so owners can delete their own legacy private profile photos.

### Priority 2 — Code Quality, Leaks, Compliance & Scalability
8. **`P1-13`, `P1-14`, `NEW-01`, `P1-15`, `NEW-02`:** Wire Terms/Privacy links in `step01_account_setup_screen.dart`, dispose leaked `TextEditingController`s (`vibe_screen.dart:944`, `step11_photos_screen.dart:296`, `profile_screen.dart:323,326`), add missing `mounted` checks (`NEW-02`), and replace swallowed exceptions with error/retry UI (`P1-15`).
9. **`P1-19` + `P2-26`:** Filter Realtime `messages` listeners, remove redundant 60s chat polling, debounce `VibeScreen` resume refetches, paginate Vibe reels, and replace raw `Image.network` / `shrinkWrap` lists.
10. **`P1-11` + `P1-12`:** Incrementally decompose 4,904-line `DatabaseService`.
11. **`P2` & `P3` Backlog:** Edge Function rate limits & `ai-wingman` prompt injection/`x-goog-api-key` (`P2-14`–`P2-16`), private post/reel media protection (`P2-04`), `verification-docs` size limit (`P2-05`), `HelpCenterScreen` FAQ search & support backend (`NEW-04`), dark-mode color fixes (`NEW-03`, `P2-17`), WebRTC timer/Bluetooth/ICE/service fixes (`P2-20`–`P2-25`), and physical two-device WebRTC/FCM/R8 QA.

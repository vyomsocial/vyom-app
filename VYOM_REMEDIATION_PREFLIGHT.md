# VYOM — Remediation Preflight Report (Phase 0)

**Date:** December 7, 2026  
**Workspace Root:** `c:\Users\Administrator\Desktop\Vyom`  
**Git Repository:** Not initialized (`.git` = `False`)  
**Reference Reports:** `VYOM_FINAL_VERIFIED_FINDINGS_REGISTER.md`, `VYOM_FINAL_FEATURE_COMPLETION_MATRIX.md`, `VYOM_FINAL_REMEDIATION_ROADMAP.md`, `VYOM_FINAL_DEPENDENCY_AND_REGRESSION_MAP.md`, `VYOM_FINAL_PRODUCTION_READINESS_VERDICT.md`.

---

## 1. Current Repository State & Existing Changes on Disk

The workspace currently contains:
- **`202`** Dart files in `lib/`, **`25`** Dart test files in `test/` (including `test/ui_ux_remediation_test.dart`), **`38`** SQL migrations in `supabase/migrations/`, **`2`** pgTAP suites in `supabase/tests/`, **`4`** Edge Functions in `supabase/functions/`, and **`2`** Kotlin files in `android/app/src/main/kotlin/`.
- **Recent changes already present on disk** (not yet committed because `.git` is absent):
  1. **Batch 1 & 2 + SQL-01/02:** `app_routes.dart`, `route_names.dart`, `auth_service.dart`, `reset_password_screen.dart`, `splash_screen.dart`, `welcome_screen.dart`, `database_service.dart`, `batch1_batch2_regression_test.dart`, `profile_media_detail_test.dart`, `202612061001_batch2_authorization_and_discover_pagination.sql`, `202612061002_fix_community_join_requests_policies.sql`, `batch2_authorization.test.sql`.
  2. **UI/UX Remediation (Batches UI-1 through UI-7):**
     - `vibe_screen.dart`, `step11_photos_screen.dart`, `profile_screen.dart`, `selfie_verification_screen.dart`, `create_post_screen.dart`, `travel_mode_screen.dart` (controller disposal & async `mounted` guards).
     - `step01_account_setup_screen.dart`, `help_center_screen.dart` (Terms/Privacy links wired to `RouteNames.codex`; Help Center FAQ search & honest support validation).
     - Dark theme color fixes across `subscription_tiers_screen.dart`, `selfie_verification_screen.dart`, `email_auth_bottom_sheet.dart`, `create_post_screen.dart`, `question_before_like_screen.dart`, `concierge_screen.dart`, `create_profile_wizard_screen.dart`, `step06_interests_screen.dart`, `step11_photos_screen.dart`, `step13_prompts_screen.dart`, `public_profile_view_screen.dart`, `follow_list_sheet.dart`, `report_user_screen.dart`, `universal_search_screen.dart`, `video_upload_screen.dart`, `ai_chat_assistant_screen.dart`.
     - `chats_screen.dart` (`CustomScrollView` + `SliverList.separated`).
     - `VyomNetworkImage` replacements in `welcome_screen.dart`, `community_header.dart`, `date_vault_screen.dart`, `post_date_debrief_screen.dart`, `date_journal_screen.dart`, `step16_preview_screen.dart`, `match_comparison_screen.dart`, `virtual_date_home_screen.dart`.
     - Error/retry handling in `profile_screen.dart`, `vibe_screen.dart`, `community_screen.dart`, `vyom_ai_screen.dart`, `double_date_screen.dart`, `mystery_match_screen.dart`, `main_shell.dart`.
     - New `test/ui_ux_remediation_test.dart` (formatting passed; `dart analyze lib` currently running; `flutter test` not yet re-run since UI/UX edits).

---

## 2. Findings Status Before Batch A

### Already Fixed in Source (Verified or Awaiting Final UI Test Re-Run)
- **Batch 1 & 2:** `P0-02` (Discover pagination), `P1-01` (demo bypass gate & route guards), `P1-03` (password recovery).
- **SQL (Runtime Not Verified):** `P0-01`, `P1-05`, `P1-06`, `P1-07`, `P1-08`, `SQL-01`, `SQL-02`.
- **UI/UX (Awaiting `flutter test` Re-Run):** `P1-13` (Terms/Privacy links), `P1-14` & `NEW-01` (controller disposal), `P1-15` (swallowed exceptions), `NEW-02` (`mounted` guards), `NEW-03` & `P2-17` (dark mode colors), `NEW-04` partial (FAQ search fixed; support ticket backend still missing).

### Still Open (Organized by Batch)
- **Batch A:** `P1-02` (`FlutterSecureStorage` session encryption), `P2-07` (`allowBackup="false"`), `P1-09` (owner private photo delete), `P1-10` (reconcile duplicate `202612030001` — **BLOCKED on remote `schema_migrations` inspection**), `P2-01` (`security_invoker = true` on `discoverable_profiles_v2`), `P2-02`–`P2-06` (chat delete/calls block checks, private post/reel media, `verification-docs` size limit, legacy chat paths), `P2-08` (clear `SharedPreferences` on logout/delete), `P2-09` (normalize auth errors), `P2-14`–`P2-16` (Edge Function prompt injection, `x-goog-api-key`, rate limits).
- **Batch B:** `P1-16` (`vyom_start_call_v1` advisory lock + debounce), `P1-17` (FCM `deleteToken()` + device-token reassignment), `P1-18` (notification tap stack/cold-start), `P2-20`–`P2-25` (WebRTC timers, Bluetooth, ICE restart, early-fail, `CallForegroundService.onTaskRemoved`, missed/failed dismiss push).
- **Batch C:** Stories creation/24h expiration, Community realtime group chat, Chat camera/voice/video/document attachments (all require new SQL tables, RLS, Storage rules, and `delete-account` cleanup).
- **Batch D:** `NEW-04` backend (`support_tickets` table + RLS), `P2-19` (`travel_plans` table + RLS), `P2-10` (`AiConsentManager` Supabase hydration), `P2-11` (scoped GDPR export), `P3-07` (Read Receipts, 2FA, username check).
- **Batch E:** `P0-03` (Google Play Billing integration or clean free-release UI removal), `settings_screen.dart:356` membership text.
- **Batch F:** `P1-19` (filtered Realtime `messages` listeners, drop 60s chat poll, debounce Vibe resume), `P2-26` (Vibe pagination, `connectivity_plus` offline banner), `P1-11`/`P1-12` (incremental `DatabaseService` repository split), `P3-08` (guard 289 `print`/`debugPrint` calls).
- **Batch G:** `P1-04` (R8/ProGuard), `P2-12` (`usesCleartextTraffic="false"` — note: listed in prompt under `P2-12`/`P3-03` alongside App Links), `P3-03` (Verified Android App Links), `P3-09` (`README.md`), physical-device QA.

---

## 3. Missing Tests & Migration Dependencies

- **Missing Tests:**
  - `test/ui_ux_remediation_test.dart` needs to be executed with `flutter test --no-pub --concurrency=1`.
  - No unit tests yet for `SecureLocalStorage` (`P1-02`), FCM multi-account/tap routing (`P1-17`/`P1-18`), Edge Function rate limits/prompt sanitization (`P2-14`–`P2-16`), or Batches C–E.
  - pgTAP suites (`chat_authorization.test.sql` 87 assertions, `batch2_authorization.test.sql` 12 assertions) have **not** been executed (`psql`/`supabase`/`docker` unavailable locally).
- **Migration Dependencies & Potential Regressions:**
  - **Critical Blocker (`P1-10`):** Duplicate `202612030001` prefix in `supabase/migrations/` must be reconciled against remote `supabase_migrations.schema_migrations` before deploying any SQL migrations. Per project rules, we will NOT guess/rename/delete existing migrations without remote history evidence; we can author new forward-only SQL migrations locally for Batch A–D while flagging remote reconciliation as a deployment prerequisite.
  - **Session Migration Risk (`P1-02`):** Switching `Supabase.initialize` to `FlutterSecureStorage` without migrating existing `SharedPreferences` sessions will force-logout existing users.
  - **R8 Risk (`P1-04`):** Enabling R8 requires ProGuard keep rules for `flutter_webrtc`, `firebase_messaging`, and `supabase_flutter` and physical-device verification.

---

## 4. Exact Implementation Order

1. **Immediate Verification:** Finish `dart analyze lib`, run `dart analyze test`, and run `flutter test --no-pub --concurrency=1` to verify the UI/UX batch edits already on disk.
2. **Batch A** (Critical Security & Stability) → Stop for review.
3. **Batch B** (WebRTC, FCM & Messaging Reliability) → Stop for review.
4. **Batch C** (Stories, Community Group Chat & Attachments) → Stop for review.
5. **Batch D** (Help Center, Travel Mode & Privacy) → Stop for review.
6. **Batch E** (Google Play Billing / Free-Release Cleanup) → Stop for review.
7. **Batch F** (Performance, Realtime Filtering & `DatabaseService` Split) → Stop for review.
8. **Batch G** (Android R8 Release Hardening & Final Reports) → Stop for review.

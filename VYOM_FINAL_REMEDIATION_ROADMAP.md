# VYOM — Final Remediation Roadmap (Batches A–G)

**Date:** December 7, 2026  
**Prerequisite:** Before deploying any new migrations (`Batch A`+), reconcile duplicate migration `202612030001` (`P1-10`) against staging/remote `supabase_migrations.schema_migrations` and run `chat_authorization.test.sql` + `batch2_authorization.test.sql`.

---

### Batch A — Critical Security, Leaks & P0/P1 Fixes
- **Scope:** `P1-02` + `P2-07` (Secure session storage + `allowBackup="false"`), `P1-09` (owner delete private photos), `P1-10` (reconcile `202612030001`), `P1-13` (wire Terms/Privacy links), `P1-14` + `NEW-01` (dispose `TextEditingController`s), `P2-02`–`P2-06`, `P2-08`, `P2-09`, `P2-14`–`P2-16`.
- **Files:** `lib/core/services/auth_service.dart`, new `secure_local_storage.dart`, `android/app/src/main/AndroidManifest.xml`, `step01_account_setup_screen.dart`, `vibe_screen.dart`, `step11_photos_screen.dart`, `profile_screen.dart`, `email_auth_bottom_sheet.dart`, `supabase/functions/ai-wingman/index.ts`, `send-incoming-call-notification/index.ts`, `delete-account/index.ts`.
- **Migrations:** New migration fixing `vyom_photos_media_delete_guard_v1` (`P1-09`), `verification-docs` `file_size_limit` (`P2-05`), `delete_conversation_messages_v1` / `calls_read_participant` block checks (`P2-02`, `P2-03`), `discoverable_profiles_v2` `security_invoker = true` (`P2-01`), and `vyom_private_profile_media_objects` cascade FK (`P3-01`).
- **Tests & Acceptance:** `flutter test`, pgTAP storage/RLS tests, Edge Function rate-limit tests; legacy `SharedPreferences` sessions migrate cleanly to `FlutterSecureStorage`.

### Batch B — WebRTC, Notifications, Account Lifecycle & Messaging Reliability
- **Scope:** `P1-16` (restore `vyom_lock_user_pair_v1` in `vyom_start_call_v1` + UI debounce), `P1-17` (FCM `deleteToken()` on logout + device-token reassignment), `P1-18` (fix notification tap stack wipe & cold-start race), `P2-20`–`P2-25` (WebRTC timer disposal, Bluetooth preference, ICE restart queue/reset, early-fail hang, `CallForegroundService.onTaskRemoved`, missed/failed `dismiss` push), `P1-15` (surface error/retry UI).
- **Files:** `webrtc_call_controller.dart`, `individual_chat_screen.dart`, `call_push_notification_service.dart`, `auth_service.dart`, `main_shell.dart`, `CallForegroundService.kt`, plus error-state screens.
- **Migrations:** New migration updating `vyom_start_call_v1` and `vyom_register_call_push_token_v1`.
- **Tests & Acceptance:** Concurrent `vyom_start_call_v1` pgTAP test, multi-account FCM token test, cold/warm notification tap test, physical two-device WebRTC call verification.

### Batch C — Stories, Group Chat & Message Attachments
- **Scope:** Story creation/upload + 24h expiration; real-time Community circle group chat; camera, voice note, video, and document attachments in `individual_chat_screen.dart`.
- **Files:** `profile_stories_screen.dart` + new story composer, `circle_detail_screen.dart` + group chat widget, `individual_chat_screen.dart`, `database_service.dart`.
- **Migrations:** New tables (`stories`, `community_messages`, `community_message_reads`) with RLS, Storage bucket/path rules for story & group media, and `delete-account` cleanup updates.
- **Tests & Acceptance:** pgTAP tests for story visibility/blocks and community-member-only group chat; Flutter widget tests for attachment pickers & upload limits.

### Batch D — Help Center, Travel Mode & Privacy Center
- **Scope:** `NEW-04` (`HelpCenterScreen` live FAQ filter + backend ticket submission), `P2-19` (cloud-synced Travel Mode), `P2-10` (`AiConsentManager` Supabase hydration), `P2-11` (scoped GDPR export instead of world-readable Downloads), `P3-07` (implement or remove Read Receipts, 2FA, and simulated username check).
- **Files:** `help_center_screen.dart`, `travel_mode_screen.dart`, `ai_consent_manager.dart`, `privacy_center_screen.dart`, `step01_account_setup_screen.dart`, `database_service.dart`.
- **Migrations:** New `support_tickets` and `travel_plans` tables with strict owner RLS.
- **Tests & Acceptance:** Widget + RLS tests verifying users can only read/create their own support tickets and travel plans.

### Batch E — Subscriptions & Google Play Billing (`P0-03`, `P2-17`)
- **Scope:** Integrate `in_app_purchase` + Google Play Developer API verification Edge Function, OR remove/hide paid subscription UI for initial free release; fix `subscription_tiers_screen.dart` dark-mode cards and `settings_screen.dart:356` membership status.
- **Files:** `pubspec.yaml`, `paywall_screen.dart`, `subscription_tiers_screen.dart`, `settings_screen.dart`, new `verify-play-purchase` Edge Function.
- **Migrations:** New `user_subscriptions` / `entitlements` table (service-role write only, owner `SELECT` RLS).
- **Tests & Acceptance:** Sandbox Play Billing purchase, renewal, and restore verification (or clean removal of commercial claims).

### Batch F — UI/UX, Dark Mode & Performance
- **Scope:** `NEW-02` (6 missing `mounted` checks), `NEW-03` (17-screen hardcoded `Colors.white`/`Colors.black` theme fixes), `P1-19` (scoped Realtime channels, remove 60s chat polling, debounce Vibe resume), `P2-26` (replace 7 `shrinkWrap` lists, paginate Vibe reels, replace 9 `Image.network` with `VyomNetworkImage`, `connectivity_plus` offline banner), `P1-11`/`P1-12` (incremental `DatabaseService` repository split), `P3-08` (guard 289 `print`/`debugPrint` calls).
- **Migrations:** None (verify indexes on `vyom_reels (created_at DESC)` and `messages (conversation_id, created_at DESC)`).
- **Tests & Acceptance:** Dark/light theme golden/widget tests, memory/network call profiling, full `flutter test`.

### Batch G — Final Integration, R8 Release & Device Verification (`P1-04`, `P2-12`, `P3-03`)
- **Scope:** Enable R8/ProGuard (`isMinifyEnabled = true`, `isShrinkResources = true`) with `proguard-rules.pro`, set `android:usesCleartextTraffic="false"`, configure Verified Android App Links (`https://` + `assetlinks.json`), update `README.md` (`P3-09`), upgrade Gradle/AGP/Kotlin if needed.
- **Tests & Acceptance:** Full staging pgTAP + Edge Function run, `keytool` APK signature verification, physical-device R8 release APK QA (auth, password reset, Discover, WebRTC voice/video, FCM background wakeup, Play Billing).

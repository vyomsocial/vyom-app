# VYOM — Security Re-Audit Report

**Audit Date:** December 7, 2026  
**Scope:** Flutter client security, authentication, session storage, Edge Functions, Storage, and secret hygiene.

---

## 1. Verified Fixed Controls (Batch 1)
- **Demo Auth Bypass Removed from Release (`P1-01`):** `welcome_screen.dart:295-310` gates `'Explore App Demo Directly →'` behind `if (kDebugMode)`.
- **Route Guards Enforced (`P1-01`):** `app_routes.dart:79-125` restricts unauthenticated users to `_publicRoutes` (`initial`, `splash`, `welcome`, `codex`) and redirects authenticated users off `welcome` without loops.
- **Password Recovery Completed (`P1-03`):** `auth_service.dart:72-88,183-189`, `splash_screen.dart:140-147`, and `reset_password_screen.dart` handle `AuthChangeEvent.passwordRecovery`, cold-start recovery, and expired sessions.
- **Secret Hygiene:** No `service_role` key, private key, or hardcoded AI provider secret exists in `lib/` or `assets/`.

---

## 2. Remaining Security Vulnerabilities

- **`P1-02` (High):** Session JWTs and refresh tokens stored in plaintext `SharedPreferences` (`auth_service.dart:61-69`; `flutter_secure_storage` in `pubspec.yaml:52` is unused).
- **`P1-04` (High):** R8/ProGuard minification and obfuscation disabled in `android/app/build.gradle.kts:78-84`.
- **`P1-09` (High):** `vyom_photos_media_delete_guard_v1` (`202612060001:825-837`) prevents owners from deleting legacy private profile photos in `photos`.
- **`P1-17` (High):** Offline logout leaves FCM token bound to prior user in `call_push_tokens`, blocking subsequent users on the same device.
- **`P2-04` (Medium):** Private `community_posts` and `vyom_reels` media in `photos` readable by `anon` (`202612060001:561-567`).
- **`P2-05` (Medium):** `verification-docs` bucket has no `file_size_limit`.
- **`P2-06` (Medium):** Legacy `chat/chat_<uid>_*` paths not cleaned by `delete-account`.
- **`P2-07` (Medium):** `android:allowBackup` defaults to `true` (`AndroidManifest.xml:24-27`).
- **`P2-08` (Medium):** `SharedPreferences` user caches not cleared on logout or account deletion.
- **`P2-09` (Medium):** Raw `AuthException.message` & reset email enumeration in `email_auth_bottom_sheet.dart:111-120,153-160`.
- **`P2-11` (Medium):** Unencrypted GDPR JSON export written to world-readable Downloads directory (`privacy_center_screen.dart:489-505`).
- **`P2-12` (Medium):** Custom-scheme deep links without Verified Android App Links.
- **`P2-14` (Medium):** `ai-wingman/index.ts:86-125` interpolates `body.context` into `systemContext` (prompt injection), lacks rate limiting, and sends `GEMINI_API_KEY` in `?key=` query string.
- **`P2-15` (Medium):** `send-incoming-call-notification` `action: 'dismiss'` lacks dispatch rate limit.
- **`P2-16` (Medium):** `delete-account` and `call-turn-credentials` lack per-user rate limits; `delete-account` lacks recent-auth check; CORS is `*`.

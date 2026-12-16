# VYOM — Security Audit

**Audit Date:** December 7, 2026  
**Scope:** Authentication, Session Storage, Client-Side Security, Edge Functions, and Storage.

## 1. Authentication & Session Security (Section 4.1)
- **Session Storage (`P1-02` — SOURCE VERIFIED / AUTOMATED TEST VERIFIED):** `AuthService.initialize()` (`lib/core/services/auth_service.dart:64-76`) configures `FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce, localStorage: SecureLocalStorage())`. `SecureLocalStorage` (`lib/core/services/secure_local_storage.dart:13-110`) uses `FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true))` and migrates legacy `SharedPreferences` sessions only after verifying the secure write.
- **Demo Bypass & Route Guards (`P1-01` — SOURCE VERIFIED / AUTOMATED TEST VERIFIED):** `WelcomeScreen` demo bypass (`lib/features/auth/screens/welcome_screen.dart:298-311`) is gated behind `if (kDebugMode)`. `AppRoutes.onGenerateRoute` (`lib/core/routes/app_routes.dart:93-126`) blocks unauthenticated access to all non-public routes.
- **Password Recovery (`P1-03` — SOURCE VERIFIED / AUTOMATED TEST VERIFIED):** `AuthService.handleAuthStateChange` (`lib/core/services/auth_service.dart:84-98`) handles `AuthChangeEvent.passwordRecovery` and routes to `ResetPasswordScreen` (`lib/features/auth/screens/reset_password_screen.dart`).
- **Logout & Multi-Account Cleanup (`auth_service.dart:154-197`):** `signOut()` unregisters the FCM token, signs out Google & Supabase, and clears `SharedPreferences` except `theme_mode`, `vyom_theme_mode`, and `app_theme_mode`.
- **[AUTH-01] P2 — In-Memory Singleton Cache Leak Across Account Switches (SOURCE VERIFIED):**
  - `ProfileService.instance` (`lib/core/services/profile_service.dart:26-39`), `AiConsentManager.instance` (`lib/core/ai/ai_consent_manager.dart:11-39`), and `BillingService.instance` (`lib/core/services/billing_service.dart:25-48`) retain in-memory state (`_cachedProfile`, `_hydratedFromRemote`, `_entitlement`) across `AuthService.signOut()` in the same process.
- **[AUTH-02] P2 — `Step01AccountSetupScreen` Ignores Unconfirmed Sign-Up (`session == null`) (SOURCE VERIFIED):**
  - `lib/features/onboarding/screens/step01_account_setup_screen.dart:155-188` navigates to `onboardingFlow` without checking `response.session == null`; when email confirmation is enabled, `AppRoutes` redirects silently to `WelcomeScreen`.
- **[AUTH-03] P3 — Password Minimum Length Inconsistency & Custom-Scheme Deep Links (SOURCE VERIFIED):**
  - `email_auth_bottom_sheet.dart:506` enforces 6 chars vs 8 chars in `reset_password_screen.dart:184` and `step01_account_setup_screen.dart:366`. `AndroidManifest.xml:55-66` uses custom schemes (`com.connect.vyom://`, `io.supabase.vyom://`) rather than `autoVerify="true"` HTTPS App Links.

## 2. Client-Side Security Findings (Section 4.5)
- **[SEC-01] P1 — Hardcoded Google Places API Key in Client Source (SOURCE VERIFIED):**
  - **File:** `lib/features/date_planner/services/geoapify_place_service.dart:164-167`
  - **Evidence:** `String.fromEnvironment('GOOGLE_PLACES_API_KEY', defaultValue: '<redacted>')` embeds a live-looking API key directly in compiled Dart code.
  - **Impact:** Any party decompiling the APK can extract the key and incur unauthorized Google Places API quota/billing charges.
  - **Fix:** Remove `defaultValue`, move Places API calls behind an authenticated Supabase Edge Function, and rotate/restrict the exposed key.
- **[SEC-02] P2 — `debugPrint` Active in Release & Raw Bootstrap Error Exposure (SOURCE VERIFIED):**
  - `lib/main.dart` does not suppress `debugPrint` in `kReleaseMode`, and `lib/main.dart:80-83` renders raw `_initializationError.toString()` in a `SelectableText` widget.

## 3. Edge Function Security Findings (Section 4.4)
- **[EDGE-01] P2 — Wildcard CORS & Missing Rate Limits / Body Size Guards (SOURCE VERIFIED):**
  - `supabase/functions/call-turn-credentials/index.ts:4-9` sets `"Access-Control-Allow-Origin": "*"` (unlike the other 4 functions which restrict to `ALLOWED_ORIGIN`).
  - `supabase/functions/ai-wingman/index.ts:82` and `verify-play-purchase/index.ts:88` parse `req.json()` without a pre-parse `content-length` / byte-size cap and have no per-user rate limiting.
  - `supabase/functions/send-incoming-call-notification/index.ts:267` bypasses `vyom_claim_call_push_notification_v1` for `action === "dismiss"`, allowing repeated dismiss pushes by the caller.
- **[EDGE-02] P2 — Prompt Delimiter Escaping & Query-Param API Key (`ai-wingman/index.ts:107-118`) (SOURCE VERIFIED):**
  - User input is wrapped in `<user_context>` / `<user_prompt>` without escaping closing tags, and `GEMINI_API_KEY` is passed in the URL query string (`?key=...`) instead of the `x-goog-api-key` header.
- **Verified Positive Controls:** All 5 Edge Functions validate Bearer JWTs via `userClient.auth.getUser(token)`; `delete-account` (`account_deletion.ts:33-38, 109-155`) validates path segments and deletes storage/tokens before `auth.admin.deleteUser` (verified by 3/3 Node tests); `call-turn-credentials` uses `constantTimeEquals` for rotator secret and DB lease `vyom_acquire_turn_rotation_lease_v1`.

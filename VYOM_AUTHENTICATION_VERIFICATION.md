# VYOM — Authentication & Session Security Verification

**Verification Date:** December 6, 2026  
**Files Inspected:** `welcome_screen.dart`, `app_routes.dart`, `route_names.dart`, `reset_password_screen.dart`, `auth_service.dart`, `splash_screen.dart`, `email_auth_bottom_sheet.dart`, `database_service.dart`.

---

## 1. Batch 1 Fixes — Independent Verification

| Control | File & Lines | Verification Result |
|---|---|---|
| **Demo Bypass Gate (`P1-01`)** | `lib/features/auth/screens/welcome_screen.dart:295-310` | **VERIFIED FIXED.** `'Explore App Demo Directly →'` is wrapped in `if (kDebugMode)` and excluded from profile/release builds. |
| **Protected Route Guards (`P1-01`)** | `lib/core/routes/app_routes.dart:79-125` | **VERIFIED FIXED.** `_publicRoutes` allows only `initial`, `splash`, `welcome`, `codex`. Unauthenticated navigation to any other route (including `resetPassword`) returns `WelcomeScreen`. Authenticated navigation to `welcome` redirects to `MainShell` (or `ResetPasswordScreen` if `isPasswordRecoveryPending`). No redirect loops exist. |
| **Password Recovery Listener (`P1-03`)** | `lib/core/services/auth_service.dart:72-88` | **VERIFIED FIXED.** `Supabase.initialize` calls `instance._ensureAuthStateListener()`, which listens to `onAuthStateChange`. `AuthChangeEvent.passwordRecovery` sets `_isPasswordRecoveryPending = true` and navigates via `CallPushNotificationService.navigatorKey` to `RouteNames.resetPassword`. `signedOut` and `signOut()` clear the flag. |
| **Cold-Start Recovery (`P1-03`)** | `lib/features/auth/screens/splash_screen.dart:140-147` | **VERIFIED FIXED.** `_navigateNext()` checks `isPasswordRecoveryPending && isAuthenticated` before routing to `mainShell` / `onboardingFlow`. |
| **Password Update UI (`P1-03`)** | `lib/features/auth/screens/reset_password_screen.dart` | **VERIFIED FIXED.** Validates >= 8 chars & confirmation match, handles expired/missing session (`!hasSession`), handles `AuthException` and network errors, and calls `AuthService.instance.updatePassword(...)`. |
| **PKCE & Google OAuth** | `lib/core/services/auth_service.dart:61-69,115-138` | **VERIFIED INTACT.** `AuthFlowType.pkce` enforced; native Google Sign-In exchanges ID token via `signInWithIdToken`. |

---

## 2. Remaining Authentication & Session Risks

1. **`P1-02` (High — Remaining): Plaintext `SharedPreferences` Token Storage**
   - `pubspec.yaml:52` includes `flutter_secure_storage: ^9.2.2`, but `AuthService.initialize()` (`auth_service.dart:61-69`) does not pass a custom `LocalStorage` adapter, leaving Supabase JWTs and refresh tokens in plaintext `SharedPreferences` (compounded by `android:allowBackup` defaulting to `true` in `AndroidManifest.xml:24-27`, `P2-07`).
2. **`P2-08` (Medium — Remaining): Local Caches Not Cleared on Logout / Account Deletion**
   - `AuthService.signOut()` and `DatabaseService.deleteCurrentUserAccount()` do not clear user-scoped `SharedPreferences` keys (`vyom_ai_consent_*`, `local_profile_repository`, etc.).
3. **`P2-09` (Medium — Remaining): Raw Auth Error Disclosure & Email Enumeration**
   - `email_auth_bottom_sheet.dart:111-120,153-160` displays raw `AuthException.message` and differentiates forgot-password error vs success.
4. **`P2-12` (Medium — Remaining): Custom-Scheme Deep Links**
   - `AndroidManifest.xml:52-64` uses custom schemes (`com.connect.vyom://login-callback`, legacy `io.supabase.vyom://login-callback`) without Verified Android App Links (`https://` + `android:autoVerify="true"`).
5. **`P1-17` (High — Remaining): Offline Logout Leaves FCM Token Bound to Prior User**
   - `AuthService.signOut()` (`auth_service.dart:143-149`) catches and ignores offline unregister failures without calling `FirebaseMessaging.instance.deleteToken()`.

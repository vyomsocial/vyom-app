# VYOM — Google OAuth Architecture & Security Audit

**Date:** November 16, 2026  
**Auditor:** Senior Security Auditor & Flutter Mobile Architect  
**Application Package:** `com.connect.vyom`  
**GCP Project Number:** `571303957986` (`vyom-connect`)

---

## 1. Executive Summary

This audit evaluates the Google OAuth 2.0 implementation across Google Cloud Console, Android configuration, Supabase GoTrue authentication provider, and Flutter application code.

### Security Posture Summary
* **OAuth Architecture:** Native Google Play Services ID Token exchange with Supabase GoTrue (`signInWithIdToken`).
* **Web Client ID:** Configured and validated.
* **Android Client ID:** Configured and bound to package `com.connect.vyom` and SHA-1 certificate fingerprint.
* **Client Secret Exposure Risk:** **HIGH** — The Google OAuth client secret was exposed in plaintext conversation and must be rotated in Google Cloud Console.

---

## 2. Configuration Matrix

| Parameter | Configured Value | Verification Source | Status |
| :--- | :--- | :--- | :--- |
| **Package Name** | `com.connect.vyom` | `android/app/build.gradle.kts`, `AndroidManifest.xml` | **ALIGNED** ✅ |
| **Google Web Client ID** | `571303957986-kfnadur1gnceamj4c5r0ash7r4k7hbg1.apps.googleusercontent.com` | `google-services.json`, `supabase_constants.dart`, Supabase Auth Config | **ALIGNED** ✅ |
| **Google Android Client ID** | `571303957986-1rlcjk45tsrbq0nrsgrr6is0267704mb.apps.googleusercontent.com` | `google-services.json`, Supabase Auth Config | **ALIGNED** ✅ |
| **Debug Keystore SHA-1** | `BD:4A:FA:B4:18:65:DA:46:91:7F:A4:F8:CE:2B:88:FA:92:54:CE:6F` | `android/app/google-services.json` | **ALIGNED** ✅ |
| **Redirect URI Scheme** | `com.connect.vyom://login-callback` | `AndroidManifest.xml`, Supabase `uri_allow_list` | **ALIGNED** ✅ |
| **Google Services Gradle Plugin** | `com.google.gms.google-services:4.4.2` | `android/settings.gradle.kts`, `android/app/build.gradle.kts` | **CONFIGURED** ✅ |

---

## 3. Findings & Security Vulnerabilities

### Finding GO-01 — Exposure of Google OAuth Client Secret (Severity: High)
- **Description:** The Google OAuth Client Secret for the Web Application client ID appeared in plain text within prompt instructions.
- **Impact:** While mobile native OAuth primarily relies on client ID and certificate fingerprints, an exposed Web Client Secret allows unauthorized entities to impersonate the web client if the web redirect URIs are not strictly locked down.
- **Remediation Action:**
  1. Access Google Cloud Console: `APIs & Services` -> `Credentials`.
  2. Locate OAuth 2.0 Client ID for Web client (`571303957986-kfnadur1gnceamj4c5r0ash7r4k7hbg1`).
  3. Click **Reset Secret** to generate a new secret, and disable the old one.
  4. Update the new secret in Supabase Dashboard (`Authentication` -> `Providers` -> `Google`) or securely via Management API.
  5. Never commit client secrets to version control. Keep `.env` in `.gitignore`.

### Finding GO-02 — Missing Google Services Gradle Plugin (Severity: Medium)
- **Description:** `android/app/google-services.json` was present in the repository, but the Google Services plugin was not declared in `android/settings.gradle.kts` or applied in `android/app/build.gradle.kts`.
- **Impact:** Without this plugin, `google-services.json` is ignored during the Android build process, preventing Google Play Services from automatically reading default client IDs.
- **Remediation Applied:**
  - Added `id("com.google.gms.google-services") version "4.4.2" apply false` in `android/settings.gradle.kts`.
  - Applied `id("com.google.gms.google-services")` in `android/app/build.gradle.kts`.

### Finding GO-03 — Audience Whitelisting in Supabase (Severity: Low)
- **Description:** By default, Supabase verifies that the `aud` (audience) claim in the incoming Google ID token matches `external_google_client_id`. If an Android client produces an ID token where the audience is the Android client ID, authentication will fail with `Token audience doesn't match client_id`.
- **Remediation Applied:**
  - Configured Supabase Auth with both Web Client ID and Android Client ID so that tokens issued to either audience are accepted and securely validated.

---

## 4. End-to-End Authentication Sequence

```mermaid
sequenceDiagram
    autonumber
    actor User as User Device
    participant App as VYOM Flutter App
    participant Play as Google Play Services
    participant Supa as Supabase GoTrue Auth
    participant DB as PostgreSQL public.profiles

    User->>App: Tap "Continue with Google"
    App->>Play: GoogleSignIn.signIn(serverClientId: WebClientID)
    Play-->>App: GoogleSignInAuthentication (idToken, accessToken)
    App->>Supa: client.auth.signInWithIdToken(provider: google, idToken)
    Supa->>Supa: Verify Google signature & token claims
    Supa->>DB: Trigger handle_new_user() on auth.users insert
    DB->>DB: Upsert public.profiles (name, email, avatar)
    Supa-->>App: AuthResponse (Session, User, JWT)
    App->>App: Check isProfileComplete() -> Route to MainShell / Wizard
```

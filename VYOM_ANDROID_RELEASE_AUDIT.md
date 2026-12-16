# VYOM — Android Release & Production Audit

**Audit Date:** December 7, 2026  
**Scope:** `android/app/build.gradle.kts`, `AndroidManifest.xml`, `proguard-rules.pro`, signing, Firebase, and release hardening.

## 1. Verified Release Hardening Controls
- **R8 Minification & Resource Shrinking (`P1-04` — SOURCE VERIFIED / AUTOMATED TEST VERIFIED):**
  - `android/app/build.gradle.kts:78-90` enables `isMinifyEnabled = true`, `isShrinkResources = true`, and `proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")` for `release`.
- **ProGuard / R8 Keep Rules (`android/app/proguard-rules.pro:1-27` — SOURCE VERIFIED):**
  - Preserves Flutter embedding, `com.connect.vyom.**`, `org.webrtc.**`, `com.cloudwebrtc.webrtc.**`, `com.google.firebase.**`, `com.google.android.gms.**`, and `@androidx.annotation.Keep` (Tink / `flutter_secure_storage`).
- **Backup & Cleartext Disabled (`P2-07` — SOURCE VERIFIED / AUTOMATED TEST VERIFIED):**
  - `android/app/src/main/AndroidManifest.xml:28-29` sets `android:allowBackup="false"` and `android:usesCleartextTraffic="false"`.
- **Signing & Firebase Config (`android/app/build.gradle.kts:11-41, 69-76, 86-88`):**
  - `android/key.properties` and `android/app/google-services.json` are present locally (`Test-Path` returned `True`; values not inspected/printed).
  - `vyomReleaseSigning=true` fails the build if `key.properties` or the keystore is incomplete.
- **Deep Links & Permissions (`AndroidManifest.xml:3-23, 55-66`):**
  - Declares `com.connect.vyom://login-callback` and `io.supabase.vyom://login-callback`, `CallForegroundService` (`foregroundServiceType="microphone|camera"`), `ACCESS_COARSE_LOCATION`, `BLUETOOTH_CONNECT`, `CAMERA`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`.

## 2. Remaining Gaps & Unverified Items
- **`[ANDROID-01]` P3 — Template `TODO` Comment in `build.gradle.kts:55` (SOURCE VERIFIED):**
  - `// TODO: Specify your own unique Application ID` remains above `applicationId = "com.connect.vyom"`.
- **Verification Gaps (`NOT VERIFIED / BLOCKED`):**
  - `keytool` is not on `PATH` to inspect the release signing certificate.
  - Release APK/AAB runtime on physical Android devices (R8 reflection for `flutter_webrtc`, `firebase_messaging`, `supabase_flutter`, and `flutter_secure_storage`) has **not** been tested in this audit.

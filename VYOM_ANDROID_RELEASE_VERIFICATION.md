# VYOM — Android Release Security Verification

**Verification Date:** December 6, 2026  
**Files Inspected:** `android/app/build.gradle.kts`, `android/settings.gradle.kts`, `android/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/app/src/main/kotlin/com/connect/vyom/MainActivity.kt`, `CallForegroundService.kt`.

---

## 1. Configuration Summary (No Secrets Exposed)

| Setting | Value / Status |
|---|---|
| **`applicationId` / `namespace`** | `com.connect.vyom` (`build.gradle.kts:44,56`) |
| **`versionCode` / `versionName`** | `3` / `1.0.2` (`pubspec.yaml:19`) |
| **`compileSdk` / `minSdk` / `targetSdk`** | Inherited from `flutter.*` (`build.gradle.kts:45,59,60`) |
| **AGP / Kotlin / Gradle** | `8.11.1` / `2.2.20` / `8.14.0` (`settings.gradle.kts:21-24`) |
| **Signing Config** | External `android/key.properties` + `android/app/upload-keystore.jks` (`build.gradle.kts:11-41,69-84`). *Note: `keytool` not on `PATH` to inspect embedded APK cert.* |
| **Exported Components** | `MainActivity` (`exported="true"` launcher + deep links); `CallForegroundService` (`exported="false"`). |
| **Permissions** | `INTERNET`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MICROPHONE`, `FOREGROUND_SERVICE_CAMERA`, `BLUETOOTH_CONNECT`, `CAMERA`, `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS`, `ACCESS_COARSE_LOCATION`, `VIBRATE`. |

---

## 2. Remaining Android Release Risks

1. **`P1-04` (High — Remaining): R8 / ProGuard Minification & Obfuscation Disabled**
   - `android/app/build.gradle.kts:78-84` omits `isMinifyEnabled = true`, `isShrinkResources = true`, and `proguardFiles(...)`, shipping unminified/unobfuscated bytecode.
2. **`P2-07` (Medium — Remaining): `android:allowBackup` Defaults to `true`**
   - `AndroidManifest.xml:24-27` omits `android:allowBackup="false"`, allowing ADB/cloud backup of `SharedPreferences` (including plaintext Supabase session tokens).
3. **`P2-12` (Medium — Remaining): Custom-Scheme Deep Links**
   - `AndroidManifest.xml:52-64` uses custom schemes (`com.connect.vyom://login-callback`, legacy `io.supabase.vyom://login-callback`) without Verified Android App Links (`https://` + `android:autoVerify="true"`).
4. **`P2-24` (Medium — Remaining): `CallForegroundService` `stopWithTask="false"` Without `onTaskRemoved()`**
   - `AndroidManifest.xml:66-70` & `CallForegroundService.kt`: Swiping the app from Recents during a call can leave the foreground service/notification active.
5. **`P3-03` (Low — Remaining): Implicit Cleartext & Tooling Upgrade Warnings**
   - `android:usesCleartextTraffic="false"` is not explicitly set; Flutter warns that Gradle `8.14.0`, AGP `8.11.1`, and Kotlin `2.2.20` support will soon be dropped.

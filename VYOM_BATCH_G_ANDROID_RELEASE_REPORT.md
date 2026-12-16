# VYOM — Batch G Android Release Hardening Report

Date: 2026-12-07  
Scope: `P1-04`, `P2-12`, `P3-03`, `P3-09`

## Summary of Changes

| Finding | Status | Implementation |
| --- | --- | --- |
| `P1-04` | Fixed in source (verified via release APK build & unit test) | Enabled `isMinifyEnabled = true`, `isShrinkResources = true`, and `proguardFiles` in [build.gradle.kts](file:///c:/Users/Administrator/Desktop/Vyom/android/app/build.gradle.kts) with keep rules for Flutter, WebRTC, Firebase/GMS, and Tink in [proguard-rules.pro](file:///c:/Users/Administrator/Desktop/Vyom/android/app/proguard-rules.pro). |
| `P2-12` | Fixed in source (unit tested) | Set `android:usesCleartextTraffic="false"` in [AndroidManifest.xml](file:///c:/Users/Administrator/Desktop/Vyom/android/app/src/main/AndroidManifest.xml). |
| `P3-03` | Documented (`EXTERNAL CONFIGURATION REQUIRED`) | Android App Links (`https://` autoVerify) require hosting `/.well-known/assetlinks.json` with the production Google Play App Signing SHA-256 certificate fingerprint on the verified web domain; custom schemes (`com.connect.vyom://login-callback`, `io.supabase.vyom://login-callback`) remain active. |
| `P3-09` | Verified | [README.md](file:///c:/Users/Administrator/Desktop/Vyom/README.md) documents Flutter/JDK/Android SDK requirements, Supabase/Firebase/WebRTC architecture, testing, and release signing. |

## Verification

- `flutter test --no-pub test/batch_g_android_release_test.dart`: **2/2 passed** (in Batch F/G run).
- `flutter build apk --release --no-pub`: **Succeeded** — `build/app/outputs/flutter-apk/app-release.apk` (103.2 MB).

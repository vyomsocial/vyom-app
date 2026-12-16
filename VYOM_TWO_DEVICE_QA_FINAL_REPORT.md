# VYOM — Two-Physical-Device QA Final Report

**Status:** **`PARTIALLY FIXED`** (1-Device Launch Smoke Test **PASSED**) / **`BLOCKED BY ENVIRONMENT`** (2-Device Calling/FCM/Social QA)

## 1. Executed 1-Device Release APK Smoke Test
- **Device:** `samsung SM-A505F` (Android `11`, ADB serial `RZ8M30YBTQB`)
- **Command:** `adb -s RZ8M30YBTQB install -r build\app\outputs\flutter-apk\app-release.apk` -> `Performing Streamed Install` -> **`Success`**
- **Launch:** `am start -n com.connect.vyom/.MainActivity` -> Running PID **`22609`**
- **Crash Check:** `adb -s RZ8M30YBTQB logcat -d -s AndroidRuntime:E flutter:E` -> **`0` errors** (no R8 or startup crash).

## 2. Blocked 2-Device QA Scope
- Only **1** physical Android device is attached; interactive two-account QA (Auth login/OAuth/password recovery, 2-device WebRTC voice/video/TURN/Bluetooth/background/cold-start FCM, messaging, communities, stories, account deletion) remains **BLOCKED BY ENVIRONMENT** per `VYOM_ANDROID_DEVICE_QA_CHECKLIST.md`.
- **Manual User Action Required:** **YES** — Attach a second physical Android device and complete `VYOM_ANDROID_DEVICE_QA_CHECKLIST.md`.

# VYOM — Defects, Bugs, and Production Blockers Log

This document records all confirmed technical defects, unimplemented dependencies, and architectural bugs discovered during the technical audit of the VYOM application.

---

## Severity Index
- **CRITICAL:** Prevents core functionality from executing, violates app store guidelines, causes crashes on physical devices, or constitutes severe compliance violations.
- **HIGH:** Feature exists only as visual simulation; core business logic is mocked or disconnected from the backend.
- **MEDIUM:** Secondary feature defect, missing platform integration, or unhandled edge cases.
- **LOW:** Code cleanliness, configuration hygiene, or minor visual discrepancies.

---

## 1. Critical Defects (Blockers)

### [BUG-01] Missing Android Runtime Permissions
- **File Path:** `android/app/src/main/AndroidManifest.xml:1-5`
- **Class / Node:** `<manifest>`
- **Severity:** **CRITICAL**
- **Actual Problem:** Only `android.permission.INTERNET` is declared. The application implements Camera, Microphone, File Picker, Location, and Notification features without declaring corresponding Android permissions. Calling these features on Android 13+ devices triggers runtime crashes.
- **Evidence:**
  ```xml
  <manifest xmlns:android="http://schemas.android.com/apk/res/android">
      <uses-permission android:name="android.permission.INTERNET"/>
      <application ...>
  ```
- **Recommended Solution:** Add the following permissions inside `<manifest>`:
  ```xml
  <uses-permission android:name="android.permission.CAMERA" />
  <uses-permission android:name="android.permission.RECORD_AUDIO" />
  <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
  <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
  <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
  <uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
  <uses-permission android:name="android.permission.READ_MEDIA_VIDEO" />
  <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
  ```

---

### [BUG-02] Broken Google Services Gradle Integration
- **File Path:** `android/app/build.gradle.kts:1-5` & `android/build.gradle.kts:1-6`
- **Class / Node:** `plugins { ... }`
- **Severity:** **CRITICAL**
- **Actual Problem:** `google-services.json` is present in `android/app/`, but the Google Services plugin is not applied. Native Google Sign-In and future Firebase services cannot resolve the client configuration.
- **Evidence:**
  ```kotlin
  // android/app/build.gradle.kts
  plugins {
      id("com.android.application")
      id("dev.flutter.flutter-gradle-plugin")
      // MISSING: id("com.google.gms.google-services")
  }
  ```
- **Recommended Solution:**
  1. In `android/build.gradle.kts`, add:
     ```kotlin
     buildscript {
         dependencies {
             classpath("com.google.gms:google-services:4.4.2")
         }
     }
     ```
  2. In `android/app/build.gradle.kts`, add:
     ```kotlin
     plugins {
         id("com.android.application")
         id("dev.flutter.flutter-gradle-plugin")
         id("com.google.gms.google-services")
     }
     ```

---

### [BUG-03] Mock GDPR / DPDP Account Deletion
- **File Path:** `lib/features/privacy/screens/privacy_center_screen.dart:173-199`
- **Class / Function:** `_PrivacyCenterScreenState._showDeleteConfirmationDialog`
- **Severity:** **CRITICAL**
- **Actual Problem:** Confirming account deletion displays a SnackBar without executing any deletion query or signing the user out. Violates Google Play User Data policy and GDPR/DPDP privacy laws.
- **Evidence:**
  ```dart
  ElevatedButton(
    style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
    child: const Text('Confirm Deletion', style: TextStyle(color: Colors.white)),
    onPressed: () {
      Navigator.pop(ctx);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account scheduled for permanent erasure.')),
      );
    },
  )
  ```
- **Recommended Solution:**
  Invoke a secure backend deletion function:
  ```dart
  onPressed: () async {
    Navigator.pop(ctx);
    final success = await DatabaseService.instance.deleteCurrentUserAccount();
    if (success) {
      await AuthService.instance.signOut();
      if (!context.mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, RouteNames.welcome, (route) => false);
    }
  }
  ```

---

### [BUG-04] Mock User Abuse & Harassment Reporting
- **File Path:** `lib/features/safety/screens/report_user_screen.dart:41-49`
- **Class / Function:** `_ReportUserScreenState._submitReport`
- **Severity:** **CRITICAL**
- **Actual Problem:** Reports submitted by users are not written to the database or transmitted to an admin moderation queue.
- **Evidence:**
  ```dart
  void _submitReport() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.primary,
        content: Text('Report securely submitted. Our trust & safety team is reviewing it.'),
      ),
    );
    Navigator.pop(context);
  }
  ```
- **Recommended Solution:** Connect to `DatabaseService.instance.submitUserReport(...)` to insert into `public.reports` with reporter and reported user IDs.

---

### [BUG-05] Hardcoded Conversation Channel ID in One-on-One Chat
- **File Path:** `lib/features/chat/screens/individual_chat_screen.dart:23`
- **Class / Function:** `_IndividualChatScreenState._conversationId`
- **Severity:** **CRITICAL**
- **Actual Problem:** `_conversationId` is hardcoded as `'elena_vance_chat'`. Tapping any chat thread opens the exact same channel and writes messages to it.
- **Evidence:**
  ```dart
  class _IndividualChatScreenState extends State<IndividualChatScreen> {
    final TextEditingController _textController = TextEditingController();
    final List<ChatMessageModel> _messages = List.from(MockRepository.sampleMessages);
    static const String _conversationId = 'elena_vance_chat';
  ```
- **Recommended Solution:** Pass `ChatThreadModel` or `conversationId` dynamically through `Navigator.pushNamed(context, RouteNames.chatConversation, arguments: thread)`.

---

### [BUG-06] Mock Payment & In-App Purchase Flow
- **File Path:** `lib/features/subscriptions/screens/paywall_screen.dart:82-87`
- **Class / Function:** `_PaywallScreenState.build`
- **Severity:** **CRITICAL**
- **Actual Problem:** Upgrading membership triggers a mock SnackBar. No Google Play Billing or RevenueCat API is connected.
- **Evidence:**
  ```dart
  PrimaryButton(
    label: 'Upgrade to Black Tier',
    icon: Icons.diamond_outlined,
    onPressed: () {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment mock triggered. Welcome to VYOM Elite! 💎')),
      );
      Navigator.maybePop(context);
    },
  )
  ```
- **Recommended Solution:** Integrate `purchases_flutter` (RevenueCat) or `in_app_purchase`, configure SKU identifiers in Google Play Console, and verify transaction receipts via webhooks.

---

## 2. High Severity Defects

### [BUG-07] One-Shot Chat Fetching Without Real-Time Listener
- **File Path:** `lib/features/chat/screens/individual_chat_screen.dart:31-50`
- **Class / Function:** `_IndividualChatScreenState._loadInitialMessages`
- **Severity:** **HIGH**
- **Actual Problem:** `DatabaseService.instance.streamMessages` exists, but `IndividualChatScreen` only executes a one-time fetch during `initState`. It does not listen to incoming messages from the remote peer in real-time.
- **Evidence:**
  ```dart
  @override
  void initState() {
    super.initState();
    _loadInitialMessages(); // One-time fetch only! No StreamSubscription!
  }
  ```
- **Recommended Solution:** Subscribe to `DatabaseService.instance.streamMessages(_conversationId)` and store the `StreamSubscription` to cancel in `dispose()`.

---

### [BUG-08] Simulated Audio Calling (Voice Call Screen)
- **File Path:** `lib/features/call/screens/voice_call_screen.dart:9-100`
- **Class / Function:** `VoiceCallScreen`
- **Severity:** **HIGH**
- **Actual Problem:** Voice call interface is a pure visual mockup with a hardcoded timer string (`03:42 • Resonance 94.8%`) and avatar without RTC signaling or audio streaming.
- **Recommended Solution:** Integrate Agora RTC or LiveKit Flutter SDK for peer-to-peer audio transmission.

---

### [BUG-09] Simulated Video Calling (Video Call Screen)
- **File Path:** `lib/features/call/screens/video_call_screen.dart:8-100`
- **Class / Function:** `VideoCallScreen`
- **Severity:** **HIGH**
- **Actual Problem:** Displays a static image (`AssetConstants.discoverElena`) with hardcoded call duration (`04:28 • HD 1080p`).
- **Recommended Solution:** Integrate Agora Video SDK or LiveKit client with WebRTC camera capture.

---

### [BUG-10] Simulated Video Feed in Vibe Tab
- **File Path:** `lib/features/vibe/screens/vibe_screen.dart:42-100`
- **Class / Function:** `VibeScreen`
- **Severity:** **HIGH**
- **Actual Problem:** The video feed is built with static avatars, fallback container colors, and mock comments. No `video_player` plugin is integrated.
- **Recommended Solution:** Add `video_player` or `better_player` package and connect to video URLs stored in Supabase Storage or Cloudflare Stream.

---

### [BUG-11] Simulated Biometric & Video Liveness Verification
- **File Path:** `lib/features/auth/screens/selfie_verification_screen.dart` & `lib/features/trust/screens/video_verification_screen.dart`
- **Class / Function:** `SelfieVerificationScreen`, `VideoVerificationScreen`
- **Severity:** **HIGH**
- **Actual Problem:** The 3D selfie scan and video liveness checks are simulated with timers and progress bars. No camera frame capture or backend biometric analysis exists.
- **Recommended Solution:** Integrate native camera preview or Google ML Kit Face Mesh for active liveness verification.

---

## 3. Medium & Low Severity Defects

### [BUG-12] Missing Geolocation Package for "Explore Nearby"
- **File Path:** `lib/features/discover/screens/discover_screen.dart:456-515`
- **Class / Function:** `_DiscoverScreenState._handleExploreNearby`
- **Severity:** **MEDIUM**
- **Actual Problem:** "Explore Nearby" modal shows an "Enable Location" button, but clicking it only dismisses the modal with a mock SnackBar. No `geolocator` package is installed.
- **Recommended Solution:** Add `geolocator: ^13.0.0` and fetch device GPS coordinates.

---

### [BUG-13] Missing Push Notifications System
- **File Path:** `lib/features/notifications/screens/notifications_screen.dart:1-50`
- **Class / Function:** `NotificationsScreen`
- **Severity:** **MEDIUM**
- **Actual Problem:** Notification list is a static hardcoded array. No FCM or Supabase database webhook triggers exist.
- **Recommended Solution:** Integrate `firebase_messaging` and `flutter_local_notifications`.

---

### [BUG-14] Release Signing Configured with Debug Keystore
- **File Path:** `android/app/build.gradle.kts:32-38`
- **Class / Node:** `buildTypes.release`
- **Severity:** **LOW**
- **Actual Problem:** Release builds are configured to sign with debug keys:
  ```kotlin
  buildTypes {
      release {
          signingConfig = signingConfigs.getByName("debug")
      }
  }
  ```
- **Recommended Solution:** Configure production upload keystore in `key.properties` and bind to `signingConfigs.create("release")`.

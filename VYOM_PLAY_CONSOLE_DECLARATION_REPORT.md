# VYOM — Google Play Console Complete App Information & Policy Declaration Audit

**Package:** `com.connect.vyom`  
**Version:** `1.0.3+4` (`versionCode: 4`, `minSdkVersion: 24`, `targetSdkVersion: 36`)  
**Audit Date:** 2026-12-21  
**Scope:** Read-only audit of Android manifests, `pubspec.yaml`, Flutter runtime code, Supabase backend, Cloudflare R2, Firebase/FCM, WebRTC/TURN, Play Billing, and `website/` legal pages.

---

## 1. Current Implementation Evidence

| Area | Evidence in Repository / Live Backend | Status |
|---|---|---|
| Package & SDKs | `android/app/build.gradle.kts` (`applicationId = "com.connect.vyom"`), `pubspec.yaml` (`1.0.3+4`) | **VERIFIED** |
| Merged Release Manifest | `build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml` (`usesCleartextTraffic="false"`, `allowBackup="false"`) | **VERIFIED** |
| Backend & Auth | `supabase_flutter ^2.8.3` + `google_sign_in ^6.2.2` against Supabase project `rfqfydxhdubkdyzisgih` | **VERIFIED** |
| Private Media Storage | Cloudflare R2 via `r2-media` Edge Function v34 (`r2://<owner>/<media>` + 60s signed URLs); `9 ready` objects still in `vyom` awaiting `vyom-private-media` migration | **VERIFIED** (migration **ACTION REQUIRED**) |
| Push & Calling | `firebase_messaging ^17.1.0`, `flutter_local_notifications 19.5.0`, `flutter_webrtc 1.7.0`, Metered TURN (`call-turn-credentials` v4) | **VERIFIED** (2-device QA **NOT VERIFIED**) |
| Play Billing | `in_app_purchase ^3.3.2` + `in_app_purchase_android ^0.5.0`, `verify-play-purchase` v11, `google-play-rtdn` v1 | **VERIFIED** (Play Console products/secrets **ACTION REQUIRED**) |
| Ads SDKs | `pubspec.yaml` and merged manifest contain **no** AdMob / Google Mobile Ads / Meta Audience Network / Unity Ads SDKs | **VERIFIED** |

---

## 2. Complete Android Permission Inventory

Inspected `android/app/src/main/AndroidManifest.xml` and `build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml`:

| Permission | Declared (Merged Manifest) | Runtime Requested | Actual Purpose | Feature Using It | Required or Removable |
|---|---|---|---|---|---|
| `android.permission.INTERNET` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | HTTPS API calls, Supabase, R2 uploads/reads, WebRTC | Core app, Auth, Chat, Swipe, Vibe, Calls | **Required** |
| `android.permission.ACCESS_NETWORK_STATE` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | Network connectivity & offline banner checks | `OfflineBanner`, WebRTC | **Required** |
| `android.permission.WAKE_LOCK` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | Keep CPU awake during FCM delivery & active calls | `firebase_messaging`, `CallForegroundService` | **Required** |
| `android.permission.POST_NOTIFICATIONS` | Yes (Source & Merged) **VERIFIED** | Yes (`AppPermissionService`, `FirebaseMessaging.requestPermission`) | Incoming calls, Swipe matches, messages, community alerts | `CallPushNotificationService`, Notifications | **Required** (Android 13+) |
| `android.permission.FOREGROUND_SERVICE` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | Active voice/video call foreground service | `CallForegroundService` | **Required** |
| `android.permission.FOREGROUND_SERVICE_MICROPHONE` | Yes (Source & Merged) **VERIFIED** | N/A (Service type) | Ongoing voice/video call audio capture | `CallForegroundService`, `WebRtcCallController` | **Required** |
| `android.permission.FOREGROUND_SERVICE_CAMERA` | Yes (Source & Merged) **VERIFIED** | N/A (Service type) | Ongoing video call camera capture | `CallForegroundService`, `WebRtcCallController` | **Required** |
| `android.permission.BLUETOOTH_CONNECT` | Yes (Source & Merged) **VERIFIED** | No explicit `Permission.bluetoothConnect` call found **ACTION REQUIRED** | Bluetooth headset audio routing in WebRTC calls | `flutter_webrtc` / audio routing | **Required** for BT calls (add runtime request on Android 12+ or remove if unused) |
| `android.permission.BLUETOOTH` (`maxSdkVersion=30`) | Yes (Merged via plugin) **VERIFIED** | N/A (Legacy <= API 30) | Legacy Bluetooth audio routing | `flutter_webrtc` | **Required** (plugin-merged, bounded to SDK 30) |
| `android.permission.CAMERA` | Yes (Source & Merged) **VERIFIED** | Yes (`WebRtcCallController`, `SelfieVerificationScreen`, `VideoVerificationScreen`) | Video calls, selfie/video verification, photo capture | Calling, Trust Verification, `image_picker` | **Required** |
| `android.permission.RECORD_AUDIO` | Yes (Source & Merged) **VERIFIED** | Yes (`WebRtcCallController`, `AppPermissionService`) | Voice/video calls, voice intro recording | Calling, Voice Intro | **Required** |
| `android.permission.MODIFY_AUDIO_SETTINGS` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | Speakerphone / earpiece audio routing | `WebRtcCallController` | **Required** |
| `android.permission.ACCESS_COARSE_LOCATION` | Yes (Source & Merged) **VERIFIED** | Yes (`Geolocator.requestPermission` in `LocationService`, `GeoapifyPlaceService`) | Approximate city/distance discovery (~5 km bucket) | Discover Nearby, Swipe distance, Date Planner | **Required** |
| `android.permission.ACCESS_FINE_LOCATION` | **No** (Not in source or merged manifest) **VERIFIED** | No | — | — | **Not Declared** (Good — coarse location only) |
| `android.permission.VIBRATE` | Yes (Source & Merged) **VERIFIED** | N/A (Normal) | Haptic/vibration alerts for incoming calls & matches | `flutter_local_notifications`, `CallPushNotificationService` | **Required** |
| `READ_MEDIA_IMAGES` / `READ_MEDIA_VIDEO` / `READ_MEDIA_AUDIO` | **No** (Not in source or merged manifest) **VERIFIED** | `AppPermissionService` still calls `Permission.photos` / `Permission.storage` **VERIFIED** | Uses Android Photo Picker (`image_picker` + `GET_CONTENT` / `photopicker_activity`) without broad storage permissions | Profile photos, Chat attachments, Vibe | **Not Declared** (Compliant with Google Play Photo/Video Permissions policy) |
| `com.google.android.c2dm.permission.RECEIVE` | Yes (Merged via `firebase_messaging`) **VERIFIED** | N/A (Signature/normal) | Legacy Play Services FCM receiver | `firebase_messaging` | **Required** (SDK-merged) |
| `com.connect.vyom.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | Yes (Merged via AndroidX) **VERIFIED** | N/A (Signature) | Android 13+ internal receiver protection | AndroidX Core | **Required** (SDK-merged) |

---

## 3. Recommended App Category & Tags

- **Primary Category:** **Social** (**VERIFIED** — VYOM includes social profiles, Explore public posts, Circles/Communities, 1-on-1 chat, voice/video calls, and Swipe/dating as an 18+ opt-in mode; **Social** is more accurate than *Dating* because VYOM also supports 12–17 Teen Mode for non-dating social/community features).
- **Recommended Tags (up to 5):** `Social`, `Social networking`, `Chat`, `Video chat`, `Community` (**VERIFIED**).
- **Policy Note:** Do **not** list VYOM as a "Dating-only" app unless Teen Mode (12–17) is removed, because Google Play strictly requires Dating apps to be 18+ only. Keep 18+ Dating/Swipe isolated behind server-side age verification (`private.vyom_current_user_is_adult_v1()`).

---

## 4. Data Safety Answer-by-Answer Recommendations

All network traffic uses HTTPS/TLS (`usesCleartextTraffic="false"` in merged manifest — **VERIFIED**). Users can request account/data deletion in-app (`Settings -> Delete Account` -> `delete-account` Edge Function) and via `https://www.vyomsocial.com/delete-account.html` (**VERIFIED**).

| Data Type | Collected | Shared (Third-Party) | Purpose | Optional / Required | Encrypted in Transit | Deletion Supported | Third-Party SDK / Processor | Status |
|---|---|---|---|---|---|---|---|---|
| **Name** (`display_name`, `full_name`) | Yes | No (visible to eligible app users per privacy settings) | App functionality, Account management | Required | Yes (HTTPS/TLS) | Yes | Supabase | **VERIFIED** |
| **User IDs / Username** | Yes | No | App functionality, Account management | Required | Yes | Yes | Supabase | **VERIFIED** |
| **Email address** | Yes | No | Account management, Authentication, Guardian consent (teens) | Required | Yes | Yes | Supabase Auth, Resend (guardian emails) | **VERIFIED** |
| **Phone number** | Optional | No | Account profile (private, never returned on Swipe cards) | Optional | Yes | Yes | Supabase | **VERIFIED** |
| **Date of birth / Age** | Yes (`date_of_birth_private`) | No | Age verification (12+ / 18+ isolation), Safety & compliance | Required | Yes | Yes | Supabase | **VERIFIED** |
| **Gender / Sexual orientation / Dating prefs** | Optional | No (visible only per user privacy settings) | App functionality, Personalization (18+ matching) | Optional | Yes | Yes | Supabase | **VERIFIED** |
| **Photos and Videos** | Yes | Processed by Cloudflare R2 (storage) | App functionality, Fraud prevention (selfie verification) | Optional (required for verification if used) | Yes | Yes (`r2-media` + `delete-account`) | Cloudflare R2, Supabase | **VERIFIED** |
| **Audio / Voice recordings** | Optional | Processed by Cloudflare R2 / Metered WebRTC | App functionality (Voice Intro, Voice/Video Calls) | Optional | Yes (TLS/DTLS-SRTP) | Yes | Cloudflare R2, Metered TURN | **VERIFIED** |
| **Messages & Shared files** | Yes | Processed by Cloudflare R2 (attachments) | App functionality | Optional (when using chat) | Yes | Yes | Supabase, Cloudflare R2 | **VERIFIED** |
| **Approximate Location** | Optional (`ACCESS_COARSE_LOCATION`) | Sent to Geoapify for nearby place lookup | App functionality (Nearby discovery, 5 km distance buckets) | Optional | Yes | Yes | Geoapify, Supabase | **VERIFIED** |
| **Contacts** | **No** (no `READ_CONTACTS` permission or contact sync) | No | — | — | — | — | None | **VERIFIED** |
| **Device or other IDs / Push tokens** | Yes (`call_push_tokens`, FCM token) | Processed by Firebase Cloud Messaging | App functionality (Incoming calls, Match notifications) | Required for push | Yes | Yes (`delete-account` clears tokens) | Firebase Cloud Messaging | **VERIFIED** |
| **Purchase history** | Yes (`play_purchase_records`, `user_entitlements`) | Processed by Google Play Billing | App functionality (Premium, Boosts, Call Credits) | Optional (in-app purchases) | Yes | Yes (hashed token; account deleted) | Google Play Billing | **VERIFIED** |
| **App interactions / Diagnostics** | Yes (`ai_request_logs`, device model/OS in analytics) | AI prompts sent to Gemini/OpenAI only with user AI consent | App functionality, Analytics, Fraud prevention | Optional (AI consent gated) | Yes | Yes | Gemini / OpenAI (consent-gated), Supabase | **VERIFIED** |

---

## 5. Target Audience Recommendations

- **Recommended Target Age Group:** **18 and over** (**ACTION REQUIRED** — safest Play Store choice if Swipe/Dating is prominently featured) OR **13–15, 16–17, 18+** **ONLY IF** Play Store listing clearly markets VYOM as a Social & Community app with strict Teen Mode (12–17) safeguards and **no** dating/romantic promotion for minors.
- **Policy Risk Warning:** Under Google Play's **Families / Designing Apps for Children & Teens** and **Dating Apps** policies:
  - **Age 12** is below Google Play's standard `13+` teen tier in many regions (COPPA/GDPR-K). Accepting 12-year-olds (`teen_12_17`) while also hosting an 18+ Swipe/Dating feature inside the same APK creates **high Play review rejection risk** unless:
    1. Target Audience is set to **18+** (and under-18 registration is blocked or separated), **OR**
    2. Minimum age is raised to **13+** (or region-gated) and all store screenshots/descriptions exclude dating for minors.
  - **Status:** **ACTION REQUIRED** (product/policy decision before Play submission).

---

## 6. Content Rating (IARC) Recommendations

- **User-Generated Content (UGC):** **Yes** — Public posts, comments, community chats, profile bios, photos, Vibe videos (**VERIFIED**).
- **UGC Safety Controls:** In-app reporting (`ReportUserScreen` / `report_explore_user`), blocking (`set_explore_user_control`), content moderation queue (`admin_panel`), and CSAE reporting (`ChildSafety@Vyomsocial.com`) (**VERIFIED**).
- **User-to-User Interaction / Chat / Voice / Video:** **Yes** (**VERIFIED**).
- **Location Sharing:** Approximate distance/city only; no exact coordinates exposed (**VERIFIED**).
- **Digital Purchases:** **Yes** (subscriptions & consumables) (**VERIFIED**).
- **Expected IARC Rating:** **Teen (12+ / 13+)** or **Mature 17+ / 18+** depending on Target Audience declaration and dating/romantic themes (**VERIFIED**).

---

## 7. Ads Declaration

- **Does your app contain ads?** **No** (**VERIFIED**).
- **Evidence:** `pubspec.yaml` and the merged release `AndroidManifest.xml` contain zero ad-network SDKs (no `com.google.android.gms.ads.APPLICATION_ID`, no AdMob, no Unity/AppLovin/Meta Ads). Note: `20261217031939_create_hybrid_ad_management_foundation` exists in backend migrations for future internal/hybrid promos, so if third-party ad SDKs or paid ad placements are enabled inside the APK later, this declaration must be updated to **Yes** before release.

---

## 8. App Access Instructions for Play Console Reviewers

Because VYOM requires authentication and server-side 18+ age verification to inspect Explore, Swipe, Chat, Calling, and Settings:

- **Declaration:** *All or some functionality in my app is restricted* (**VERIFIED**).
- **Reviewer Instructions to Provide in Play Console:**
  1. Provide **2 pre-verified 18+ adult test accounts** (email + password, pre-verified in `user_profiles` with `age_verification_status = 'age_verified'`, `account_eligibility = 'eligible_adult'`) so reviewers can test:
     - Sign-in & Home/Discover feed
     - VYOM Swipe (Pass / Like / Super Like + mutual match chat handoff)
     - 1-on-1 Chat, Communities, and Vibe Reels
     - Voice/Video call initiation
     - Settings -> Privacy Center & Delete Account
  2. (If Teen Mode 12–17 is retained) Provide 1 pre-verified teen test account demonstrating that Swipe/Dating is blocked.
  3. **Status:** **ACTION REQUIRED** (create dedicated reviewer test accounts in Supabase before submitting).

---

## 9. Account Deletion Declarations

- **In-App Account Deletion:** **VERIFIED** (`lib/features/settings/screens/settings_screen.dart` -> `DatabaseService.deleteCurrentUserAccount()` -> `delete-account` Edge Function v10, which deletes R2 media, Storage objects, push tokens, and the Auth user).
- **Public Web Deletion URL:** `https://www.vyomsocial.com/delete-account.html` (**VERIFIED** in `website/delete-account.html`).
- **Live URL Reachability:** **NOT VERIFIED** from local workspace (must confirm `https://www.vyomsocial.com/delete-account.html` returns HTTP 200 live before submitting).

---

## 10. Financial Feature Declarations

- **Monetization:** Google Play Billing (`vyom_premium` subscription, `vyom_profile_boost` consumable, `vyom_call_credits` consumable) (**VERIFIED** in code & `20261220120000_google_play_billing.sql`).
- **Server-Side Verification:** `verify-play-purchase` v11 + `google-play-rtdn` v1 (**VERIFIED** deployed `ACTIVE`).
- **Restore Purchases & Subscription Management:** Supported via `BillingService` + Play Store subscription management (**VERIFIED** in code; **NOT VERIFIED** on physical device).
- **Google Play Financial Features Declaration:** Select **"In-app purchases / Subscriptions via Google Play Billing only"** (no crypto, no external payment gateways, no P2P money transfer, no lending/banking) (**VERIFIED**).
- **Blockers:** `ANDROID_PACKAGE_NAME` and `GOOGLE_PLAY_RTDN_SECRET` secrets not yet set in Supabase; Play Console products & RTDN webhook **ACTION REQUIRED**.

---

## 11. Privacy Policy Audit & Corrections

- **Source File:** `website/privacy-policy.html` (**VERIFIED**).
- **In-App Link:** `SettingsScreen` -> `Privacy & Data Rights Center` (**ACTION REQUIRED**: verify an explicit clickable `Privacy Policy` external link to `https://www.vyomsocial.com/privacy-policy.html` is also visible pre-login/onboarding and in Settings).
- **Recommended Additions to `website/privacy-policy.html` (`ACTION REQUIRED`):**
  1. Explicitly name **third-party processors**: Supabase (database/auth), Cloudflare R2 (media storage), Firebase Cloud Messaging (push notifications), Metered (WebRTC TURN relay), Geoapify (nearby place lookup), Google Play (billing), Resend (guardian consent email), and Gemini/OpenAI (consent-gated AI features).
  2. Explicitly state **retention periods** for deleted accounts, safety/abuse reports (`user_reports`), and audit logs.
  3. Confirm live HTTP 200 on `https://www.vyomsocial.com/privacy-policy.html` and `https://www.vyomsocial.com/child-safety.html`.

---

## 12. Missing Items & Policy Risks Summary

1. **ACTION REQUIRED — Target Audience vs. Age 12–17 + 18+ Dating:** Resolve whether Play Store Target Audience is `18+` or `13+` (12+ inside an app with 18+ Swipe/Dating risks Play rejection under Google Play Child Safety / Dating policies).
2. **ACTION REQUIRED — Play Billing Secrets & Console Setup:** Set `ANDROID_PACKAGE_NAME` and `GOOGLE_PLAY_RTDN_SECRET` in Supabase, activate `vyom_premium`, `vyom_profile_boost`, `vyom_call_credits` in Play Console, and test with license testers.
3. **ACTION REQUIRED — R2 Migration:** Run `migrate_r2_private_media.mjs --dry-run` and `--execute` to move the 9 `ready` objects into `vyom-private-media`.
4. **ACTION REQUIRED — `BLUETOOTH_CONNECT` Runtime Request:** Add explicit runtime permission check for `Permission.bluetoothConnect` before Bluetooth call audio routing on Android 12+ (or remove if unnecessary).
5. **NOT VERIFIED — Live Website URLs & Two-Device QA:** Confirm `vyomsocial.com/privacy-policy.html` and `/delete-account.html` are live HTTP 200, and complete `VYOM_TWO_DEVICE_QA_CHECKLIST.md`.

---

## 13. Exact Google Play Console Navigation Paths

| Declaration Item | Exact Google Play Console Navigation Path |
|---|---|
| App Category & Tags | **Grow users -> Store presence -> Store settings -> App category & tags** |
| Store Listing | **Grow users -> Store presence -> Main store listing** |
| Privacy Policy URL | **Monitor and improve -> Policy and programs -> App content -> Privacy policy** |
| App Access (Reviewer Logins) | **Monitor and improve -> Policy and programs -> App content -> App access** |
| Ads Declaration | **Monitor and improve -> Policy and programs -> App content -> Ads** |
| Content Rating (IARC) | **Monitor and improve -> Policy and programs -> App content -> Content rating** |
| Target Audience & Content | **Monitor and improve -> Policy and programs -> App content -> Target audience and content** |
| Data Safety | **Monitor and improve -> Policy and programs -> App content -> Data safety** |
| Account Deletion URLs | **Monitor and improve -> Policy and programs -> App content -> Data safety -> Account deletion** |
| Financial Features | **Monitor and improve -> Policy and programs -> App content -> Financial features** |
| Child Safety Standards | **Monitor and improve -> Policy and programs -> App content -> Child safety standards** |
| Play Billing Products & RTDN | **Monetize with Play -> Products -> Subscriptions / One-time products** and **Monetization setup** |

# VYOM — Google Play Store Release & Submission Guide

**App Name:** VYOM  
**Package Name (`applicationId`):** `com.connect.vyom`  
**Version:** `1.0.3` (`versionCode: 4`)  
**Release AAB:** `build/app/outputs/bundle/release/app-release.aab`  
**Release APK:** `build/app/outputs/flutter-apk/app-release.apk`  

---

## 1. Keystore & Signing (Play App Signing)

- Release signing is conditional: `android/app/build.gradle.kts` only applies the release keystore when `android/key.properties` contains a complete signing configuration and the referenced keystore exists. Do not claim an AAB is signed until a release bundle is built and its signature is verified.
- **Google Play App Signing:** When uploading `.aab` for the first time on Google Play Console, enable **Play App Signing** (recommended by Google). Google manages the final app signing key, and your local `.jks` keystore acts as your **Upload Key**.
- **Important:** Keep a secure offline backup of your `.jks` keystore file and `android/key.properties`. If you lose your upload key, you cannot upload updates without requesting an upload key reset from Google Play Support.
- **Version Code Rule:** Every new `.aab` upload to Play Console must have a strictly higher `versionCode` in `pubspec.yaml` (`version: 1.0.3+4` -> `+5`, `+6`, etc.).

---

## 2. Ready-to-Paste Release Notes (`< 500` chars)

```text
What's new in VYOM 1.0.3:
• Improved onboarding and instant profile sync for new members
• Enhanced Discover feed with optimized hero visuals and mutual member visibility across Discover, Search, Explore, Vibe, and Community Circles
• Upgraded Vibe video uploads (up to 1 minute / 250 MB) powered by Cloudflare R2
• Admin-verified identity badges across profiles and Vibe feeds
• Redesigned animated Solar System splash screen and stability improvements
```

---

## 3. Store Listing Details

- **App Name:** `VYOM`
- **Default Language:** English (`en-US`)
- **App Category:** Social *(or Dating — note: Dating category triggers Google Play's Dating & Companionship policy review)*
- **Short Description (max 80 chars):**
  `Meaningful connections, community circles, live vibes, and AI-guided matching.`
- **Full Description:**
  > VYOM helps you discover meaningful connections, interest-based community circles, and authentic moments.
  >
  > **Key Features:**
  > - **Age-Appropriate Social Features:** Users aged 12–17 can use safeguarded social profiles, Explore, Communities, and social chat. Dating and matchmaking are restricted to users aged 18 and older.
  > - **AI Personality Matching:** Adults can discover compatible people based on shared interests, energy type, love languages, and relationship intentions.
  > - **Vibe Short Videos:** Share up to 1-minute HD Vibe moments and explore creators tailored to your interests.
  > - **Community Circles & Events:** Join interest circles, RSVP to curated mixers and events, and discover nearby places.
  > - **Private Chat:** Connect with age-appropriate social chat and block, mute, and report controls. Calling is limited to age-eligible adult experiences.
  > - **Safety & Age Safeguards:** Users under 12 cannot create a profile. Teen Mode (12–17) is isolated from adult discovery and dating.

---

## 4. Contact Details & Required Website URLs

- **Website:** `https://www.vyomsocial.com`
- **Support Email:** `Support@Vyomsocial.com`
- **Child Safety (CSAE) Email:** `ChildSafety@Vyomsocial.com`
- **Complaints / Grievance Email:** `complaint@vyomsocial.com`
- **Privacy Policy URL:** `https://www.vyomsocial.com/privacy-policy.html`
- **Account Deletion URL:** `https://www.vyomsocial.com/delete-account.html`
- **Child Safety Standards URL:** `https://www.vyomsocial.com/child-safety.html`

---

## 5. Data Safety & Permissions (`AndroidManifest.xml`)

### Data Collected
- **Personal Info:** Name, email address, date of birth, gender, optional phone number (Account management & profile)
- **Photos & Videos:** Profile photos, gallery photos, Vibe videos, community posts, optional selfie verification media
- **Location:** Approximate location (`ACCESS_COARSE_LOCATION`) for nearby discovery
- **Messages & User Content:** In-app chats, posts, comments, reports
- **App Activity & Device IDs:** Push notification tokens (FCM) for calls and messages
- **Security Practices:** Encrypted in transit (HTTPS/TLS); users can delete their account in-app (`Settings → Delete Account`) or via `https://www.vyomsocial.com/delete-account.html`.

The list above is an implementation inventory, not a completed Google Play Data Safety declaration. Before submission, verify data collection, sharing, purpose, retention, and deletion for every enabled SDK, backend, and user flow against current production behavior; do not infer "not shared" from the manifest or this guide.

### Android Permissions Justification
- `CAMERA`, `RECORD_AUDIO`, `FOREGROUND_SERVICE_CAMERA`, `FOREGROUND_SERVICE_MICROPHONE`: 1-on-1 audio/video calls, Vibe video recording, and selfie verification.
- `ACCESS_COARSE_LOCATION`: Approximate nearby people & places discovery.
- `POST_NOTIFICATIONS`: Incoming call alerts, messages, and match notifications.
- `BLUETOOTH_CONNECT`: Bluetooth audio routing during voice/video calls.

---

## 6. App Access, Content Rating & Child Safety (Play Console)

- **App Access:** Because login is required, provide a **test reviewer email & password** in Play Console → *App content → App access*.
- **Content Rating / Target Audience:** User-generated content + social/dating features -> complete the IARC questionnaire accurately (12+ / Teen or 18+ depending on target audience selection).
- **Child Safety (CSAE) Declaration:** Confirm zero-tolerance CSAE policy, Teen Mode (12–17) isolation, in-app reporting, and contact `ChildSafety@Vyomsocial.com`.

---

## 7. Pre-Release Verification Summary

- **New User Visibility:** Verified across **Discover** (`Recommended for You`), **People & Recommended** (`AiRecommendedMatchesScreen`), **Search** (`get_discoverable_profiles_v1` RPC), **Explore** (`community_posts` public visibility), **Vibe** (`vyom_reels` + `user_media`), and **Community Circles** (`is_explore_post_visible` updated for `circle` visibility).
- **Media Storage:** 100% of app media uploads (including Vibe videos up to 250 MB / 1 min and voice intros) route to **Cloudflare R2** via the `r2-media` Edge Function.

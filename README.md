# VYOM — AI-Powered Dating & Compatibility App

**VYOM** is a high-intent, editorial romance and AI compatibility mobile application engineered in Flutter for Android. The user interface reproduces the exact Google Stitch "Velvet & Rose" light design system with haute-couture typography, warm porcelain foundations, crimson accents, and AI matchmaking intelligence.

---

## Table of Contents
1. [Project Overview](#project-overview)
2. [Flutter Setup & Requirements](#flutter-setup--requirements)
3. [Project Architecture & Structure](#project-architecture--structure)
4. [Installation & Dependency Resolution](#installation--dependency-resolution)
5. [Running the Android Application](#running-the-android-application)
6. [Building Production APK / AAB](#building-production-apk--aab)
7. [Asset Management & Google Stitch Preservations](#asset-management--google-stitch-preservations)
8. [Design System & Theme Tokens](#design-system--theme-tokens)
9. [Navigation & Route Map](#navigation--route-map)
10. [Supabase and Edge Functions](#10-supabase-and-edge-functions)
11. [Environment and Client Configuration](#11-environment-and-client-configurations)
12. [Firebase, WebRTC, and Metered TURN](#12-firebase-webrtc-and-metered-turn)
13. [Testing](#13-testing)
14. [Google Play Billing](#14-google-play-billing)
15. [Android Release Signing and Artifacts](#15-android-release-signing-and-artifacts)

---

## 1. Project Overview

- **Application Name**: VYOM
- **Tagline**: Find Your Chemistry. Discover Your Person.
- **Brand Identity**: Velvet & Rose Haute-Couture Romance
- **Target Platform**: Android
- **Flutter Framework Version**: 3.47.0 (Dart 3.13.0)
- **Primary Package ID**: `com.connect.vyom`
- **Source of Truth**: Flutter source in this repository; Stitch exports are design references.

---

## 2. Flutter Setup & Requirements

Before building or running the project, verify that the following tools are installed on your machine:

- **Flutter SDK**: `^3.47.0` (channel stable)
- **Dart SDK**: `^3.13.0`
- **Java Development Kit**: JDK 17 (`JAVA_HOME` pointing to `C:\Program Files\Java\jdk-17`)
- **Android SDK**: Build-Tools, Platform-Tools, CMake, NDK (`C:\Users\Administrator\AppData\Local\Android\Sdk`)
- **Android Studio / VS Code**: With Flutter and Dart plugins installed

---

## 3. Project Architecture & Structure

The app is organized by feature under `lib/features`, with shared routing,
theme, Supabase services, permissions, protected media, AI providers, and
call-notification services under `lib/core`. The tree below is a representative
outline rather than a complete screen inventory. Current feature areas include
authentication, onboarding, discovery, chat, calls, community, events, Vibe,
profile, safety, privacy, subscriptions, and VYOM AI.

```
vyom/
├── android/                             # Android native runner & Gradle configuration
│   ├── app/
│   │   ├── build.gradle.kts             # Application ID: com.connect.vyom
│   │   └── src/main/AndroidManifest.xml # Display Name: VYOM with INTERNET permission
├── assets/
│   ├── icons/                           # Custom vector and raster icons
│   ├── images/                          # Feature illustrations
│   ├── logos/
│   │   └── vyom_logo.png                # Supplied VYOM logo artwork
│   └── reference_screens/               # 55 original Stitch screen screenshots
├── docs/
│   └── design/
│       ├── DESIGN_LIGHT.md              # Velvet & Rose Light design tokens
│       └── DESIGN_DARK.md               # Velvet & Rose Dark design tokens
├── lib/
│   ├── main.dart                        # Application bootstrap & system chrome configuration
│   ├── app.dart                         # MaterialApp, AppTheme & Named Route binding
│   ├── core/
│   │   ├── constants/
│   │   │   ├── app_constants.dart       # App titles, tags, slogans
│   │   │   └── asset_constants.dart     # Centralized asset and Stitch image CDN URLs
│   │   ├── routes/
│   │   │   ├── route_names.dart         # Static route identifier constants
│   │   │   └── app_routes.dart          # Centralized RouteGenerator with transitions
│   │   ├── theme/
│   │   │   ├── app_colors.dart          # Velvet & Rose color palette tokens
│   │   │   ├── app_dimensions.dart      # 4pt/8pt rhythm, corner radii & elevation shadows
│   │   │   ├── app_text_styles.dart     # Shared Manrope typography scale
│   │   │   └── app_theme.dart           # Unified Material 3 ThemeData configuration
│   │   └── widgets/
│   │       ├── buttons/
│   │       │   └── primary_button.dart  # Pill-shaped rose gradient action buttons
│   │       ├── cards/
│   │       │   └── interactive_chip.dart# Dynamic tag selection chips
│   │       └── navigation/
│   │           ├── custom_app_bar.dart  # Fixed header with VYOM logo & tune triggers
│   │           └── custom_bottom_nav_bar.dart # 5-tab nav with pulsing Rose AI trigger
│   ├── features/
│   │   ├── main_shell.dart              # IndexedStack shell managing primary tabs
│   │   ├── auth/screens/
│   │   │   ├── welcome_screen.dart      # Welcome, Apple/Google/Phone auth & avatar cluster
│   │   │   └── selfie_verification_screen.dart # 3D Biometric selfie check
│   │   ├── onboarding/screens/
│   │   │   └── intentions_screen.dart   # Step 2 of 4 intentions selector
│   │   ├── discover/screens/
│   │   │   └── discover_screen.dart     # Primary Tab 1: Profile deck, why you match, actions
│   │   ├── chat/screens/
│   │   │   ├── chats_screen.dart        # Primary Tab 2: Dynamic ribbon, admirers teaser, chats
│   │   │   └── individual_chat_screen.dart # 1-on-1 chat with wingman assist & call triggers
│   │   ├── vyom_ai/screens/
│   │   │   └── vyom_ai_screen.dart      # Primary Tab 3: Neural match engine, openers, radar
│   │   ├── community/screens/
│   │   │   ├── community_screen.dart    # Primary Tab 4: Exclusive circles, discussions
│   │   │   └── vip_events_screen.dart   # Curated VIP singles in-person mixers
│   │   ├── profile/screens/
│   │   │   ├── profile_screen.dart      # Primary Tab 5: Hero showcase, 92% ring, stats
│   │   │   ├── profile_detail_screen.dart # Deep dive bio, lifestyle, compatibility
│   │   │   ├── astrology_heatmap_screen.dart # Synastry alignment heatmap matrix
│   │   │   └── chemistry_quiz_screen.dart # Interactive attachment style quiz
│   │   ├── call/screens/
│   │   │   ├── voice_call_screen.dart   # AI voice communication with live waveform
│   │   │   └── discreet_exit_screen.dart# Realistic simulated emergency exit call
│   │   ├── date_planner/screens/
│   │   │   ├── date_planner_screen.dart # Curated date venue booking
│   │   │   ├── date_confirmation_screen.dart # Confirmed reservation itinerary
│   │   │   └── date_vault_screen.dart   # Encrypted post-date debriefs & reflections
│   │   ├── subscriptions/screens/
│   │   │   └── paywall_screen.dart      # VYOM Elite Black Tier paywall & benefits
│   │   ├── settings/screens/
│   │   │   └── settings_screen.dart     # Preferences, notifications & membership
│   │   └── codex/screens/
│   │       └── codex_screen.dart        # Philosophy, Safety guidelines & Privacy policy
│   ├── models/                          # Data models for profiles, chats, circles & posts
│   └── repositories/
│       └── mock_repository.dart         # Extracted Google Stitch mock data
├── test/
│   └── widget_test.dart                 # Widget test suite ensuring smoke test integrity
├── pubspec.yaml                         # Dependency definitions & asset declarations
└── README.md                            # Comprehensive project guide
```

---

## 4. Installation & Dependency Resolution

Navigate to the project root directory:

```bash
cd C:\Users\Administrator\Desktop\Vyom
```

Fetch and install all dependencies:

```bash
flutter pub get
```

Run static analysis to confirm zero errors and zero warnings:

```bash
dart analyze lib
```

Execute the widget test suite:

```bash
flutter test
```

---

## 5. Running the Android Application

To launch the app on an Android emulator or a connected physical Android device:

```bash
# Verify connected devices
flutter devices

# Run in debug mode
flutter run --dart-define-from-file=.geoapify.json
```

In VS Code, choose **VYOM (local Geoapify config)** from Run and Debug to use
the same ignored local config file.

The Discover "Places Near You" preview uses Geoapify to show up to 20 nearby
restaurants, cafes, and bars within 10 km. Place cards open the location in
Google Maps. The Date Planner uses the same service and can search within 10 km
of the device's current location. It requests up to 100 places per page, follows
up to 10 pages, removes duplicate places, and sorts the results by distance. If
the 1,000-result cap is reached, the screen identifies the results as partial.
Store the key in the ignored local `.geoapify.json` file and pass it with
`--dart-define-from-file=.geoapify.json` when running or building a release. The
key is included in the client binary; restrict it in Geoapify and configure
usage limits. The app does not send the key to VYOM servers.

The local JSON file should contain:

```json
{"GEOAPIFY_API_KEY":"your-geoapify-api-key"}
```

---

## 6. Building Production APK / AAB

To compile an Android release APK:

```bash
flutter build apk --release --dart-define-from-file=.geoapify.json
```

To compile an Android App Bundle (AAB) for Google Play:

```bash
flutter build appbundle --release --dart-define-from-file=.geoapify.json
```

---

## 7. Asset Management & Google Stitch Preservations

1. **Brand Logo**: The supplied VYOM logo is bundled in `assets/logos/vyom_logo.png` and used across the app.
2. **Reference Screenshots**: All 55 Google Stitch screen mockups are stored in `assets/reference_screens/` for 1:1 visual comparison.
3. **High-Resolution CDN Imagery**: Remote Google Stitch photo assets are referenced centrally via `AssetConstants` with safe offline fallbacks.
4. **Design Token Specifications**: The complete token markdowns are saved in `docs/design/DESIGN_LIGHT.md` and `docs/design/DESIGN_DARK.md`.

---

## 8. Design System & Theme Tokens

- **Primary Colors**:
  - `primary`: `#B9003B` (Romantic Rose)
  - `primaryContainer`: `#DD2A51`
  - `secondary`: `#B91641`
  - `surface`: `#FFF7FA` (Warm Porcelain)
  - `onSurface`: `#1E1B1D` (Velvet Noir)
  - `outlineVariant`: `#E3BDBF`
- **Typography**: Locally bundled Manrope with a Noto Sans Devanagari fallback.
- **Rhythm & Elevation**: 4pt/8pt spacing rhythm, 9999px full pill curves for interactive actions, and frosted glass blur overlays.

---

## 9. Navigation & Route Map

### Primary Navigation (Bottom Bar)
1. **Discover** (`/discover` or Tab 0): Match cards, compatibility score, "Why you match", swipe actions.
2. **Chats & Likes** (`/chats` or Tab 1): Admirers carousel, secret reveals, message threads.
3. **Vyom AI** (`/vyom-ai` or Tab 2): Center action button; Neural match engine, curated openers, live chat chemistry radar, bio polish suite.
4. **Community** (`/community` or Tab 3): Exclusive circles, local group meetups, trending discussion threads.
5. **Profile** (`/profile` or Tab 4): Hero profile showcase, 92% circular completion progress, quick stats, chemistry radar.

### Secondary User Journeys
- **Authentication**: `/welcome` → `/onboarding` → `/selfie-verification` → `/main`
- **Full Compatibility**: `/profile-detail` → `/synastry-heatmap` → `/chemistry-quiz`
- **Live Communication**: `/chat-conversation` → `/voice-call`
- **Safety Tools**: `/discreet-exit` (Simulated emergency exit call)
- **Experiences**: `/vip-events` → `/date-planner` → `/date-confirmation` → `/date-vault`
- **Membership**: `/subscriptions` (Elite Black Tier Paywall)
- **Governance**: `/settings`, `/codex`, `/safety`, `/privacy`

---

## 10. Supabase and Edge Functions

VYOM uses Supabase Auth, Postgres, Storage, and Realtime. The Flutter client
initializes Supabase in `lib/core/services/auth_service.dart`; its URL and
public anon key are client configuration, not service-role secrets. Row Level
Security must remain enabled and is the authorization boundary.

Database changes live in `supabase/migrations`. Before applying migrations to
any environment, reconcile the duplicate `202612030001` migration versions
against that environment's migration history. Run the complete migration chain
and pgTAP suite in a disposable local Supabase environment first. Never apply
production migrations from a developer machine without the database owner's
approval and a reviewed backup/rollback plan.

After resolving the duplicate version in a safe, reviewed way, the local
workflow is:

```powershell
supabase start
supabase db reset
supabase test db
supabase stop
```

For local Edge Function development, use `supabase functions serve` with a
private local environment file. Do not use `.env.example` as a secrets file.
Use `supabase migration list --linked` only as a read-only check after the
project owner has approved access to the target environment.

The Edge Functions in `supabase/functions` handle account deletion, AI
requests, call notifications, and Metered TURN credentials. Configure server
credentials as Supabase Function secrets; never put service-role, AI-provider,
Metered, or rotation secrets in Flutter, `.env.example`, or `google-services.json`.
Deploy functions only to an explicitly approved environment, for example with
`supabase functions deploy <function-name> --project-ref <approved-project-ref>`.

## 11. Environment and Client Configuration

`.env.example` is documentation only; the Flutter app does not load `.env`.
The optional Geoapify key is supplied as a compile-time define from the ignored
local `.geoapify.json` file:

```json
{"GEOAPIFY_API_KEY":"your-geoapify-api-key"}
```

Geoapify and Google API keys are present in client builds when enabled. Restrict
them by Android package name, signing certificate, allowed APIs, and usage
limits. Supabase anon/publishable keys are public identifiers; never substitute
a service-role key. Firebase Android configuration is read from
`android/app/google-services.json`; register the matching package
`com.connect.vyom` and signing certificate fingerprints in Firebase/Google
Cloud.

## 12. Firebase, WebRTC, and Metered TURN

Firebase Cloud Messaging and local notifications support incoming Android call
notifications. Keep `google-services.json` aligned with the application ID and
restrict its Google API key in Google Cloud.

Calls use the `flutter_webrtc` client, Supabase-authorized private signaling,
and the `call-turn-credentials` Edge Function. STUN-only connectivity is a
fallback, not proof that calls work on restrictive networks. The function
requires Metered and Supabase secrets configured server-side. The credential
rotation endpoint accepts a secret-authenticated `POST` with
`{"action":"rotate"}`; configure a secure external scheduler using the
`TURN_ROTATOR_SECRET` Supabase Function secret. The repository does not prove
that a scheduler is configured or that calls work on physical devices.

## 13. Testing

```powershell
flutter pub get
dart format .
flutter analyze
flutter test --concurrency=1
```

The account-deletion cleanup unit tests can be run with Node 24 or newer:

```powershell
node --test supabase/functions/delete-account/account_deletion.test.mjs
```

Run SQL/pgTAP tests only against a disposable local Supabase/PostgreSQL
environment. Verify Storage, Realtime, account deletion, push delivery, and
calling against staging test accounts; repository migrations and unit tests do
not prove deployed backend configuration.

## 14. Google Play Billing

Google Play purchase and server-verification setup, product IDs, required
Supabase secrets, RTDN configuration, and remaining integration prerequisites
are documented in [Google Play Billing setup](docs/GOOGLE_PLAY_BILLING_SETUP.md).
The repository changes do not mean the migration, Edge Functions, or Play
Console products are deployed or configured.

## 15. Android Release Signing and Artifacts

The Android application ID is `com.connect.vyom`; version name and code come
from `pubspec.yaml`. Release signing reads `android/key.properties` and its
configured keystore. Keep both out of version control and never overwrite an
existing production/upload keystore. Set
`ORG_GRADLE_PROJECT_vyomReleaseSigning=true` when building a release to fail
closed if signing configuration is missing or invalid.

```powershell
flutter build apk --debug
$env:ORG_GRADLE_PROJECT_vyomReleaseSigning = 'true'
flutter build apk --release
flutter build appbundle --release
```

Expected outputs:

- `build/app/outputs/flutter-apk/app-debug.apk`
- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/bundle/release/app-release.aab`

Verify the release signature against the Play Console upload certificate before
distribution. A local keystore existing on disk does not by itself establish
that it is the approved production signing identity.

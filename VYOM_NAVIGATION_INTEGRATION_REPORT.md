# VYOM — NAVIGATION INTEGRATION REPORT

**Project:** VYOM Flutter Social Discovery & Dating Platform  
**Target:** Android  
**Audit Date:** November 2026  
**Auditor:** Senior Flutter Architect & Mobile QA Automation Lead  

---

## 1. Global Navigation Architecture

The VYOM application employs a centralized, robust navigation structure built on Flutter's standard `MaterialApp` routing system, orchestrated through:
1. **`lib/core/routes/route_names.dart`**: Declares static constant route string names (e.g., `RouteNames.discover = '/discover'`, `RouteNames.main = '/main'`).
2. **`lib/core/routes/app_routes.dart`**: Provides declarative route mapping via `AppRoutes.routes` (`Map<String, WidgetBuilder>`) and dynamic route handling in `AppRoutes.onGenerateRoute`.
3. **`lib/core/routes/route_guards.dart`**: Verifies user session and onboarding completion states before routing to protected domains.
4. **`lib/features/main/screens/main_shell.dart`**: Persistent root container maintaining the 5 bottom navigation tabs.

---

## 2. Main Shell Bottom Navigation Integrity

The bottom navigation strictly adheres to the core product requirement:
- **Tab Index 0**: Discover (`DiscoverScreen`)
- **Tab Index 1**: Chats (`ChatListScreen`)
- **Tab Index 2**: VYOM AI (`VyomAiScreen`)
- **Tab Index 3**: Community (`CommunityScreen`)
- **Tab Index 4**: Vibe (`VibeScreen`)

### State Preservation Implementation
`MainShell` utilizes an `IndexedStack` to house all five root tabs:
```dart
body: IndexedStack(
  index: _currentIndex,
  children: const [
    DiscoverScreen(),
    ChatListScreen(),
    VyomAiScreen(),
    CommunityScreen(),
    VibeScreen(),
  ],
),
```
**Benefits Achieved:**
1. Switching between tabs retains scroll position, card stack state, input draft text, and video playback context.
2. Prevents screen re-instantiation, minimizing memory churn and redundant network calls.
3. The Profile avatar icon is strictly bound to the top-right header across all tabs and navigates directly to `RouteNames.profile`. **It is never placed in the bottom navigation bar.**

---

## 3. Dynamic Argument Handling & Crash Proofing

`AppRoutes.onGenerateRoute` protects the app from crashes when screens receive untyped, missing, or malformed arguments.

### Route Parameter Fallback Matrix

| Route | Expected Parameter | Fallback Mechanism if Missing |
|---|---|---|
| `RouteNames.individualChat` | `chatId`, `matchProfile` | Generates empty chat session or parses query params from deep links without throwing `TypeError`. |
| `RouteNames.profileDetail` | `profile` or `profileId` | Falls back to cached profile model or loads current user profile preview. |
| `RouteNames.communityDetail`| `communityId` | Uses default community ID or displays error placeholder with back action. |
| `RouteNames.eventDetail` | `event` Map | Instantiates empty event map with standard defaults. |
| `RouteNames.reportUser` | `userId`, `userName` | Gracefully prompts user to search or select reported entity. |
| `RouteNames.voiceCall` / `videoCall` | `channelId`, `callerName` | Safe defaults with active "Call Disconnected" banner if missing. |

---

## 4. Deep Linking & External Intent Resolution

VYOM handles incoming URI schemes (`vyom://` and `https://vyom.app/`):
- `/profile/{id}` ➔ Resolves to `RouteNames.profileDetail` passing `profileId`.
- `/chat/{id}` ➔ Resolves to `RouteNames.individualChat` passing `chatId`.
- `/community/{id}` ➔ Resolves to `RouteNames.communityDetail` passing `communityId`.
- `/verify-email` & `/reset-password` ➔ Caught by Supabase Auth listener, navigating user to `EmailAuthBottomSheet` reset mode or directly to `MainShell`.

Unknown routes trigger `AppRoutes.onUnknownRoute`, returning an elegant `NotFoundScreen` with a direct "Return to Discovery" action rather than crashing.

---

## 5. Screen Integration Status & Changes

### 1. Discovered Gaps & Resolutions
- **Issue:** `ExperiencesHubScreen` was registered but had no entry point from settings or discovery.  
  **Resolution:** Added "VYOM Ecosystem & Experiences Hub" in `SettingsScreen` and mapped "Activities" in `DiscoverScreen` Quick Explore.
- **Issue:** `VideoUploadScreen` in Vibe feature had no floating button or navigation trigger.  
  **Resolution:** Integrated a luxury gold-accented `FloatingActionButton` in `VibeScreen` navigating to `RouteNames.videoUpload`.
- **Issue:** `BlindMatchScreen` and `SecretCrushScreen` lacked discovery touchpoints.  
  **Resolution:** Integrated "Special Match Modes" cards in `SoulmatchHomeScreen`.
- **Issue:** `AiChatAssistantScreen` and `AiProfileOptimizerScreen` were orphaned from `VyomAiScreen`.  
  **Resolution:** Added quick action cards ("Ask Wingman AI" and "Bio Optimizer") inside `VyomAiScreen`.
- **Issue:** `ChemistryQuizScreen` and `PersonalityIntroScreen` were missing from the profile screen.  
  **Resolution:** Added discovery cards under Profile Section 3 ("Discovery & Growth").

---

## 6. Verification Status

| Navigation Component | Status | Notes |
|---|---|---|
| Main Tab Switching | `CONNECTED` | Zero latency, state preserved in IndexedStack. |
| Push & Pop Transitions | `CONNECTED` | Smooth platform-native transitions. |
| Header Profile Navigation | `CONNECTED` | Top-right avatar opens Profile across all tabs. |
| Modal Sheets & Dialogs | `CONNECTED` | Dismiss on barrier tap or cancel CTA. |
| Back Navigation Guard | `CONNECTED` | Prevents accidental app exit via double-tap or PopScope. |

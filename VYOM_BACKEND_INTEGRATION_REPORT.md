# VYOM — Backend & Database Integration Technical Audit

**Target Platform:** Supabase (PostgreSQL, GoTrue Auth, Realtime Engine, Storage)  
**Configuration Source:** `lib/core/constants/supabase_constants.dart`  
**Core Services:** `lib/core/services/auth_service.dart`, `lib/core/services/database_service.dart`, `lib/core/services/profile_service.dart`  

---

## 1. Backend Architecture Overview

The VYOM backend architecture is structured around **Supabase (BaaS)** utilizing PostgreSQL 15, GoTrue authentication with PKCE, and Realtime WebSocket broadcast. 

```
                                      ┌──────────────────────────────┐
                                      │   Google OAuth / Web Client  │
                                      └──────────────┬───────────────┘
                                                     │ ID Token Exchange
┌────────────────────────────────┐    ┌──────────────▼───────────────┐
│     VYOM Flutter Client        │───▶│    Supabase Auth (GoTrue)    │
│  (AuthService/DatabaseService) │    └──────────────┬───────────────┘
└──────────────┬─────────────────┘                   │ JWT
               │                      ┌──────────────▼───────────────┐
               ├─────────────────────▶│  PostgreSQL Public Database  │
               │   PostgREST API      │   (16 Relational Tables)     │
               │                      └──────────────────────────────┘
               ├─────────────────────▶┌──────────────────────────────┐
               │   Realtime WebSocket │    Supabase Realtime Engine  │
               │   (Messages Stream)  └──────────────────────────────┘
               │                      ┌──────────────────────────────┐
               └─────────────────────▶│   Supabase Storage (Buckets) │
                   File Uploads       └──────────────────────────────┘
```

---

## 2. PostgreSQL Database Schema & Tables Audit

From inspecting `database_service.dart` and `profile_service.dart`, the application expects **16 distinct database tables** in the `public` schema.

### Table Inventory & Wiring Status

| Table Name | Operations in Code | Expected Columns / Schema | Realtime Enabled? | Integration Quality |
| :--- | :--- | :--- | :---: | :--- |
| **`public.profiles`** | `select`, `upsert`, `order` | `id`, `full_name`, `age`, `profession`, `company`, `location`, `bio`, `avatar_url`, `tags`, `compatibility_score`, `archetype`, `updated_at` | No | **Wired (Needs RLS check)** |
| **`public.swipes`** | `upsert` | `user_id`, `target_id`, `action` (`like`, `pass`, `spark`) | No | **Wired** |
| **`public.user_follows`** | `upsert`, `delete`, `select` | `follower_id`, `target_id` | No | **Follow actions wired; profile totals require `202611290002_profile_follow_counts.sql`** |
| **`public.messages`** | `select`, `insert`, `stream`, `read`, `delete-own` | `id`, `conversation_id`, `sender_id`, `sender_name`, `content`, `created_at`, `is_read` | **Yes (`streamMessages`)** | **Wired in chat UI; requires `202611290001_realtime_chat.sql`** |
| **`public.date_journals`** | `select`, `insert` | `id`, `user_id`, `partner_name`, `date_text`, `venue`, `notes`, `rating`, `created_at` | No | **Wired** |
| **`public.travel_wishlists`**| `select`, `insert` | `id`, `user_id`, `city`, `season`, `highlights`, `sync_with`, `is_mutual`, `created_at` | No | **Wired** |
| **`public.community_posts`** | `select`, `insert` | `id`, `user_id`, `author_name`, `circle_name`, `title`, `content`, `tags`, `created_at` | No | **Wired** |
| **`public.trusted_contacts`**| `select`, `insert` | `id`, `user_id`, `name`, `phone`, `relationship`, `created_at` | No | **Wired** |
| **`public.secret_crushes`** | `select`, `insert`, `delete` | `id`, `user_id`, `contact_name`, `contact_identifier`, `status`, `created_at` | No | **Wired** |
| **`public.user_profiles`** | `select`, `upsert` | `user_id`, `display_name`, `city`, `state`, `country`, `hometown`, `languages`, `education`, `profession`, `bio`, `gender`, `date_of_birth_private`, `updated_at` | No | **Wired (ProfileService)** |
| **`public.personality_profiles`** | `upsert` | `user_id`, `energy_type`, `calm_vs_energetic`, `spontaneous_vs_planner`, `social_vs_private`, `creative_vs_analytical`, `updated_at` | No | **Wired** |
| **`public.interest_profiles`** | `upsert` | `user_id`, `interests`, `passions`, `values`, `updated_at` | No | **Wired** |
| **`public.lifestyle_profiles`** | `upsert` | `user_id`, `sleep_habits`, `workout_routine`, `diet`, `social_habits`, `updated_at` | No | **Wired** |
| **`public.relationship_preferences`** | `upsert` | `user_id`, `looking_for`, `preferred_age_min`, `preferred_age_max`, `distance_radius`, `updated_at` | No | **Wired** |
| **`public.social_preferences`** | `upsert` | `user_id`, `astrology_sign`, `zodiac_importance`, `drinking`, `smoking`, `updated_at` | No | **Wired** |
| **`public.profile_visibility`** | `upsert` | `user_id`, `is_incognito`, `approximate_distance`, `show_online_status`, `updated_at` | No | **Wired** |
| **`public.onboarding_progress`** | `select`, `upsert` | `user_id`, `current_step`, `completed_steps`, `completion_status`, `last_saved_at` | No | **Wired** |

---

## 3. Authentication & Session Management Audit

### A. Google OAuth Integration (`AuthService.signInWithGoogle`)
```dart
// Location: lib/core/services/auth_service.dart:84-112
final GoogleSignIn googleSignIn = GoogleSignIn(
  serverClientId: SupabaseConstants.googleWebClientId,
  scopes: const ['email', 'profile', 'openid'],
);
final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
return await client.auth.signInWithIdToken(
  provider: OAuthProvider.google,
  idToken: googleAuth.idToken!,
  accessToken: googleAuth.accessToken,
);
```
- **Audit Finding:** The token exchange logic adheres to Supabase's recommended native `signInWithIdToken` pattern.
- **Critical Risk:** Android builds require the Google Services Gradle plugin and proper SHA-1 / SHA-256 fingerprint registration in Google Cloud Console. Without `id("com.google.gms.google-services")` in `build.gradle.kts`, Google Sign-In will fail at runtime on physical devices.

### B. Email & Password Authentication (`AuthService.signInWithEmail` / `signUpWithEmail`)
- Implements PKCE authentication flow (`authFlowType: AuthFlowType.pkce`).
- Session is automatically persisted by `supabase_flutter` in platform secure storage.
- Auto-redirect schemes configured: `com.connect.vyom://login-callback` and `io.supabase.vyom://login-callback`.

---

## 4. Realtime Features & Messaging Audit

### Incomplete Realtime Chat Wiring:
In `lib/core/services/database_service.dart:125-139`:
```dart
Stream<List<Map<String, dynamic>>> streamMessages(String conversationId) {
  final client = _client;
  if (client == null) return const Stream.empty();
  return client
      .from('messages')
      .stream(primaryKey: ['id'])
      .eq('conversation_id', conversationId)
      .order('created_at', ascending: true);
}
```
**The Defect:**  
While `DatabaseService` provides a realtime stream helper, [individual_chat_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/chat/screens/individual_chat_screen.dart) never listens to `streamMessages`! Instead, it only calls `fetchMessages()` once during `initState()`:
```dart
// Location: lib/features/chat/screens/individual_chat_screen.dart:31-50
Future<void> _loadInitialMessages() async {
  final liveMsgs = await DatabaseService.instance.fetchMessages(_conversationId);
  // Appends to local list once and never updates when peer sends a message!
}
```
**Impact:** If User B sends a message, User A will **never** receive it in real-time unless they completely pop and reopen the screen!

---

## 5. Missing Backend Infrastructure & Unimplemented Services

| Service / Capability | Expected Backend Component | Current Status | Blocker Description |
| :--- | :--- | :---: | :--- |
| **Real-Time Voice & Video Calling** | WebRTC SFU / Agora RTC / LiveKit Gateway | **Non-Existent** | `VoiceCallScreen` and `VideoCallScreen` are static mock UI screens. No audio/video server exists. |
| **Push Notifications** | Firebase Cloud Messaging (FCM) + Supabase Database Webhooks | **Non-Existent** | No FCM tokens are registered or saved. Match alerts and chat notifications cannot be pushed to inactive users. |
| **In-App Billing & Entitlements** | Google Play Billing + RevenueCat / Supabase Edge Functions | **Non-Existent** | `PaywallScreen` only shows mock SnackBars. No server verifies receipt tokens or grants VIP roles. |
| **AI Dating Wingman & Compatibility** | OpenAI / Gemini API via Supabase Edge Function | **Mock Strings** | `VyomAiScreen` has hardcoded dating advice chips and responses. No LLM endpoint is connected. |
| **Geofencing & Distance Matrix** | PostGIS (`ST_DWithin`, `ST_DistanceSphere`) | **Client Mock** | `distanceMiles: 1.2` is hardcoded across profiles. Location coordinates are not calculated via geospatial database queries. |
| **Account Deletion & Data Export** | Supabase Edge Function / PostgreSQL CASCADE RPC | **Non-Existent** | Privacy Center has mock dialogs that do not delete rows or auth records. |
| **User Reporting & Moderation Queue** | `public.reports` table + Admin Dashboard | **Non-Existent** | `ReportUserScreen._submitReport()` does not insert into any table. |

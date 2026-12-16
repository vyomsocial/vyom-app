# VYOM — Screen Functionality Matrix & Feature Audit

This document provides a comprehensive functional classification and audit of every screen and view in the VYOM codebase.

### Classification Categories:
- **Fully Functional:** Connected to real backend/persistence, all interactive elements work end-to-end, loading and error states handled.
- **Partially Functional:** Has real backend wiring for some operations, but key features fall back to mocks, static data, or local state.
- **UI Only:** Visual interface complete, but buttons either do nothing or only trigger static dialogs/SnackBars.
- **Mock/Dummy:** Entire dataset and interactive logic are hardcoded or simulated.
- **Blocked by Missing Backend:** Feature cannot function because required cloud infrastructure (WebRTC, FCM, IAP, ML engine) is absent.

---

## 1. Primary Bottom Navigation Shell & Tabs

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **MainShell** | `lib/features/main_shell.dart` | **Fully Functional** | Internal Tab State | 5 tab switches, bottom nav interaction | Uses `IndexedStack` to preserve state across tabs. Excellent implementation. |
| **DiscoverScreen** | `lib/features/discover/screens/discover_screen.dart` | **Partially Functional** | Supabase `profiles` + `MockRepository` fallback | Swipes (Like, Pass, Spark), category tabs, AI Picks CTA, Explore Nearby | Swipe records to Supabase `swipes` table if authenticated. Explore Nearby is a static modal with no GPS `geolocator`. |
| **ChatsScreen** | `lib/features/chat/screens/chats_screen.dart` | **Mock/Dummy** | `MockRepository.chatThreads` | Filter tabs (All, AI, Unread), open thread, unlock VIP | Hardcoded chat threads. Does not query Supabase conversations table. Tapping unlock VIP pushes paywall. |
| **VyomAiScreen** | `lib/features/vyom_ai/screens/vyom_ai_screen.dart` | **UI Only** | Hardcoded AI prompts & chips | Tuning modal, profile optimizer CTA, wingman prompts | AI telemetry and responses are static mock strings. No OpenAI/Gemini/Anthropic backend integration. |
| **CommunityScreen** | `lib/features/community/screens/community_screen.dart` | **Partially Functional** | `MockRepository.communityCircles` + Supabase posts | Category filters, open circle, VIP events CTA | Circle metadata is static; community posts can query Supabase `community_posts` if available. |
| **VibeScreen** | `lib/features/vibe/screens/vibe_screen.dart` | **Mock/Dummy** | Hardcoded `VibeItem` list | Vertical swipe, like toggle, comment overlay, sound track tap | Video stream is simulated using `fallbackColor` and static avatars. Missing `video_player` / streaming backend. |

---

## 2. Authentication & Onboarding Flow

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **WelcomeScreen** | `lib/features/auth/screens/welcome_screen.dart` | **Partially Functional** | Supabase Auth (`GoTrue`) & Google Sign-In | Google Sign-In, Email bottom sheet, navigate onboarding | Google Auth and Email Auth work with live Supabase. If Google Services Gradle plugin is missing, native Google Sign-In may fail on Android. |
| **OnboardingFlowScreen** (Steps 1–17) | `lib/features/onboarding/screens/onboarding_flow_screen.dart` | **Fully Functional** | `ProfileService` + Local `SharedPreferences` + Supabase | Next/Back buttons, step validation, multi-step data persistence | Step persistence across sessions is implemented properly with auto-resumption and database synchronization. |
| **CreateProfileWizardScreen** | `lib/features/onboarding/screens/create_profile_wizard_screen.dart` | **Partially Functional** | `DatabaseService` | 4 wizard steps, bio entry, photo upload, complete profile | Form validation works. Photo selection uses `image_picker`, but storage bucket uploads need active Supabase storage bucket permissions. |
| **SelfieVerificationScreen** | `lib/features/auth/screens/selfie_verification_screen.dart` | **Mock/Dummy** | Simulated Timer & Progress | Start camera scan, align face, submit biometric | Camera feed is simulated; does not capture live camera frame. Lacks `camera` package integration. |
| **VideoVerificationScreen** | `lib/features/trust/screens/video_verification_screen.dart` | **Mock/Dummy** | Simulated state | Record 3-second motion prompt, verify head turn | UI simulation of liveness detection. No actual video capture or backend biometric analysis. |

---

## 3. Communication Suite (Chat & Calling)

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **IndividualChatScreen** | `lib/features/chat/screens/individual_chat_screen.dart` | **Partially Functional** | `MockRepository` + Supabase `messages` insert | Send message, voice call button, discreet exit | Can insert messages into Supabase `messages` table. However, `conversationId` is hardcoded to `'elena_vance_chat'`. No real-time incoming stream subscription. |
| **VoiceCallScreen** | `lib/features/call/screens/voice_call_screen.dart` | **Blocked by Missing Backend** | Hardcoded static timer | Mute toggle, speaker toggle, end call | Pure UI simulation. Timer (`03:42`) is a static string. No WebRTC/Agora audio SDK integrated. |
| **VideoCallScreen** | `lib/features/call/screens/video_call_screen.dart` | **Blocked by Missing Backend** | Static Image Asset (`discoverElena`) | Mute, flip camera, disable video, end call | Remote video is a static image asset. Call duration (`04:28`) is hardcoded. Zero video streaming infrastructure. |
| **ConversationGamesScreen** | `lib/features/chat/screens/conversation_games_screen.dart` | **UI Only** | Hardcoded prompts | Select icebreaker game, answer card, share to chat | Icebreaker cards are static. Answers are not synced across devices in real-time. |
| **DiscreetExitScreen** | `lib/features/call/screens/discreet_exit_screen.dart` | **Mock/Dummy** | Hardcoded simulated timer & audio | Trigger fake incoming rescue call, audio playback | Useful safety feature, but timer simulation and audio player rely on local UI state rather than telephony background triggers. |

---

## 4. Discovery & Dating Mechanics

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **ProfileDetailScreen** | `lib/features/profile/screens/profile_detail_screen.dart` | **Fully Functional** | Passed `ProfileModel` argument | Photo carousel, tags, astrology synastry, like/pass buttons | Renders detailed profile data cleanly with robust fallbacks and high visual fidelity. |
| **AiRecommendedMatchesScreen**| `lib/features/discover/screens/ai_recommended_matches_screen.dart` | **Mock/Dummy** | Hardcoded profiles list | Like, superlike, view profile | Renders static recommendations. No machine-learning recommendation engine backing it. |
| **BlindMatchScreen** | `lib/features/discover/screens/blind_match_screen.dart` | **UI Only** | Static blurred asset (`discoverMaya`) | Play audio prompt, reveal photos request, like | Uses `ImageFilter.blur`. Photo reveal consent and audio prompt are local UI states. |
| **SecretCrushScreen** | `lib/features/discover/screens/secret_crush_screen.dart` | **Partially Functional** | Supabase `secret_crushes` | Add contact to vault, decrypt match, delete crush | Can insert into Supabase `secret_crushes` table. Real-time phone hash matching algorithm is pending backend deployment. |
| **TravelModeScreen** | `lib/features/discover/screens/travel_mode_screen.dart` | **Partially Functional** | Supabase `travel_wishlists` | Search destination, set passport location, sync wishlist | Wishlist entries insert into Supabase. Fake GPS passport teleportation is not wired to location services. |
| **ChemistryRadarScreen** | `lib/features/soulmatch/screens/chemistry_radar_screen.dart` | **UI Only** | Hardcoded trait scores | Radar graph view, trait breakdown | Custom painter renders radar chart beautifully, but data points are hardcoded constants. |
| **SlowDatingScreen** | `lib/features/soulmatch/screens/slow_dating_screen.dart` | **UI Only** | Static profile | 24-hour countdown, unlock conversation | Countdown timer is client-side mock; doesn't persist across app restarts or enforce server-side matching locks. |
| **SpeedDatingScreen** | `lib/features/connections/screens/speed_dating_screen.dart` | **UI Only** | Static profiles | 3-minute video round prompt, next round | Speed dating event queue, matchmaking room, and timer are client-side prototypes. |
| **MysteryMatchScreen** | `lib/features/connections/screens/mystery_match_screen.dart` | **UI Only** | Static blurred profile | Reveal clues, guess hobby, unlock profile | Gamified discovery flow is hardcoded. |
| **DoubleDateScreen** | `lib/features/connections/screens/double_date_screen.dart` | **UI Only** | Static mock data | Invite wingman/wingwoman, browse paired decks | Social pair-matching backend logic does not exist. |
| **QuestionBeforeLikeScreen** | `lib/features/connections/screens/question_before_like_screen.dart` | **UI Only** | Static prompt | Answer required prompt before sending like | Submitting answer does not send payload to Supabase swipes metadata. |
| **ProfileStoriesScreen** | `lib/features/connections/screens/profile_stories_screen.dart` | **Mock/Dummy** | Static image list | Tap next story, pause, send reply | Standard Instagram-style story viewer, but stories are hardcoded local assets. |

---

## 5. Date Planner & Real-World Experiences

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **DatePlannerScreen** | `lib/features/date_planner/screens/date_planner_screen.dart` | **Partially Functional** | Local state / Database | Select venue, choose time, send invite | Form collects venue/time data, but push notification invite is not sent to partner. |
| **DateConfirmationScreen** | `lib/features/date_planner/screens/date_confirmation_screen.dart` | **UI Only** | Arguments / Static | View RSVP status, add to Google Calendar, lock date | Google Calendar API integration is absent; relies on mock SnackBar. |
| **DateVaultScreen** | `lib/features/date_planner/screens/date_vault_screen.dart` | **Partially Functional** | Supabase `date_journals` | View memories, add journal entry, rate date | Reads and writes date entries to Supabase `date_journals` table. |
| **LiveDateModeScreen** | `lib/features/date_planner/screens/live_date_mode_screen.dart` | **UI Only** | Static timer | Emergency alert button, check-in ping, stealth glance | Safety check-in countdown is client-side only. Does not send emergency SMS to trusted contacts. |
| **PostDateDebriefScreen** | `lib/features/date_planner/screens/post_date_debrief_screen.dart` | **Partially Functional** | Supabase `date_journals` | Rate chemistry, submit feedback, save to vault | Feedback submission can persist to `date_journals`. |
| **DateJournalScreen** | `lib/features/experiences/screens/date_journal_screen.dart` | **Partially Functional** | Supabase `date_journals` | Add journal entry, view date timeline | Connects to `DatabaseService.fetchDateJournals()`. |
| **TravelWishlistScreen** | `lib/features/experiences/screens/travel_wishlist_screen.dart` | **Partially Functional** | Supabase `travel_wishlists` | Add destination, view mutual matches | Connects to `DatabaseService.addTravelDestination()`. |
| **SharedDreamsScreen** | `lib/features/virtual_date/screens/shared_dreams_screen.dart` | **UI Only** | Static list | Tap dream card, vote, suggest bucket list | Visual list only. |
| **VirtualDateHomeScreen** | `lib/features/virtual_date/screens/virtual_date_home_screen.dart` | **UI Only** | Static cards | Choose virtual date activity (museum, cinema) | Activity launchers are mock SnackBars. |
| **ConciergeScreen** | `lib/features/experiences/screens/concierge_screen.dart` | **UI Only** | Hardcoded chat | Ask VIP concierge for restaurant reservations | Automated AI concierge responses are hardcoded. |
| **ExperiencesHubScreen** | `lib/features/elite/screens/experiences_hub_screen.dart` | **UI Only** | Static events | RSVP to Michelin dining or private gallery | RSVPs show mock dialogs. |

---

## 6. Trust, Safety & Privacy

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **TrustCenterScreen** | `lib/features/safety/screens/trust_center_screen.dart` | **UI Only** | Static guidelines | View safety protocols, toggle security alerts | Information hub. |
| **TrustedContactsScreen** | `lib/features/safety/screens/trusted_contacts_screen.dart` | **Partially Functional** | Supabase `trusted_contacts` | Add emergency contact, delete contact | Reads and writes to `trusted_contacts` table. Emergency SMS dispatcher is not integrated. |
| **ReportUserScreen** | `lib/features/safety/screens/report_user_screen.dart` | **Mock/Dummy** | Local state | Select reason, enter details, submit report | **CRITICAL DEFECT:** `_submitReport()` only displays a SnackBar. No payload is sent to database or admin queue. |
| **PrivacyCenterScreen** | `lib/features/privacy/screens/privacy_center_screen.dart` | **Partially Functional** | Local state + Supabase | Toggle incognito, request data, delete account | **CRITICAL DEFECT:** Account deletion and data export are mock SnackBars. User is never deleted from database. |
| **SafetyCompanionScreen** | `lib/features/trust/screens/safety_companion_screen.dart` | **UI Only** | Local state | Set live check-in timer, panic button | Panic button does not transmit coordinates to authorities or contacts. |
| **CodexScreen** | `lib/features/codex/screens/codex_screen.dart` | **Fully Functional** | Static Legal Text | Tabs (Dating Codex, Safety, Privacy Policy) | Complete, beautifully formatted legal and community guidelines text. |

---

## 7. Profile, Settings & Subscriptions

| Screen Name | File Path | Status | Data Source | Primary Actions & CTAs | Audit Notes & Blockers |
| :--- | :--- | :---: | :--- | :--- | :--- |
| **ProfileScreen** | `lib/features/profile/screens/profile_screen.dart` | **Fully Functional** | `ProfileService` + Supabase | View profile completion %, expand sections, edit profile | Live synchronization with `ProfileService` and Supabase. |
| **EditProfileScreen** | `lib/features/profile/screens/edit_profile_screen.dart` | **Fully Functional** | `ProfileService` + Supabase | Tabbed editing (Basics, Personality, Lifestyle, Photos) | Changes save to local cache and Supabase backend. |
| **ProfileManagementScreen** | `lib/features/profile/screens/profile_management_screen.dart` | **Partially Functional** | Supabase `profiles` | Update avatar, change bio, manage badges | Profile updates work. Photo uploads need live storage bucket. |
| **PublicProfileViewScreen** | `lib/features/profile/screens/public_profile_view_screen.dart` | **Fully Functional** | `ProfileService` cache | Preview public view of profile | Renders accurately according to public visibility settings. |
| **SettingsScreen** | `lib/features/settings/screens/settings_screen.dart` | **Partially Functional** | Local state / `AuthService` | Notification toggles, sign out, privacy link | Sign out properly invalidates Supabase and Google session. Other toggles are local state. |
| **NotificationsScreen** | `lib/features/notifications/screens/notifications_screen.dart` | **Mock/Dummy** | Hardcoded list | Filter notifications, mark as read | Notifications list is static mock data. Missing Firebase Cloud Messaging (FCM). |
| **HelpCenterScreen** | `lib/features/help/screens/help_center_screen.dart` | **Fully Functional** | Static FAQ data | Search FAQs, expand questions, contact support | Clean, functional FAQ accordion. |
| **UniversalSearchScreen** | `lib/features/search/screens/universal_search_screen.dart` | **Partially Functional** | Local mock search query | Search across people, places, events | Searches local collections; does not execute full-text search index on Supabase. |
| **PaywallScreen** | `lib/features/subscriptions/screens/paywall_screen.dart` | **Blocked by Missing Backend** | Hardcoded pricing | Select tier, upgrade button | **CRITICAL DEFECT:** Checkout button shows mock SnackBar. No Google Play Billing integrated. |
| **SubscriptionTiersScreen** | `lib/features/subscriptions/screens/subscription_tiers_screen.dart` | **Blocked by Missing Backend** | Hardcoded tiers | Select tier, purchase CTA | **CRITICAL DEFECT:** Pure UI mock. |

---

## Source audit correction — December 10, 2026

This matrix contains older classifications that must not be treated as current verification. A fresh source pass found that several previously marked Mock/Dummy or UI Only have since been connected to backend code:

| Screen / flow | Current source status | Remaining verification |
|---|---|---|
| Chats list | Live inbox RPC, Supabase conversation rows, refresh, and real-time reload in `chats_screen.dart`. | Live RPC/RLS and two-account behavior not verified. |
| Individual chat | Resolves real conversation IDs; loads/subscribes to messages, typing and presence; text/media sends use Supabase. | Migration-ledger reconciliation, live authorization, media access, and two-user delivery not verified. |
| Calls | WebRTC controller and Supabase signaling are wired; TURN and incoming notification Edge Functions are referenced. | Production functions/schema/secrets and physical-device call quality not verified. |
| Community posts and Circles | Live post queries, memberships, join requests, comments/polls, and Circle admin operations are wired. | Geographic eligibility still relies on client-supplied country/coordinates in the RPC; see the security report. |
| Report / block | Report inserts into `user_reports`; block is a separate persisted operation with distinct failure feedback. | Production policies and moderation queue operation not verified. |
| Privacy / account deletion | Privacy controls persist, data export builds downloadable/copyable JSON, and deletion invokes the `delete-account` Edge Function. | Production completion and export completeness not verified. |
| Vibe | Live feed inputs and video playback are present, with persisted engagement actions. | Remote storage, real feed content and playback on devices not verified. |

Some prototypes remain deliberately limited: the AI chat assistant uses canned local responses, and subscription tiers are explicitly a preview with no billing. The mobile Circle admin sheet is not the centralized Admin Panel; no Admin Panel source or hosting configuration is present in this workspace.

The Dec 10 source audit and local checks are recorded in [VYOM_APP_AUDIT_2026-12-08_REFRESH.md](./VYOM_APP_AUDIT_2026-12-08_REFRESH.md). Source inspection does not establish production readiness.

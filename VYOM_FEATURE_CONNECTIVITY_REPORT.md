# VYOM — FEATURE CONNECTIVITY REPORT

**Project:** VYOM Flutter Social Discovery & Dating Platform  
**Target:** Android  
**Audit Date:** November 2026  
**Auditor:** Senior Flutter Architect & Mobile QA Automation Lead  

---

## 1. Executive Summary

A dating and social application cannot function as isolated screens; it requires cohesive flows where actions in one feature immediately inform, update, and link to adjacent features.

This report documents the verification and cross-connectivity of the seven primary user journeys in VYOM.

---

## 2. Core User Journey End-to-End Traces

### Journey 1: Discovery ➔ Profile Detail ➔ Match ➔ Chat
1. **Entry:** User lands on `DiscoverScreen` (Tab 0). Profile card deck renders curated recommendation stack.
2. **Action - Card Tap:** Tapping anywhere on the recommendation card or the info pill pushes `RouteNames.profileDetail` with the active profile object.
3. **Action - Action Bar:** User can perform:
   - **Pass (Left Swipe / X button):** Pops top card and advances deck.
   - **Like (Right Swipe / Heart button):** Dispatches like to Supabase backend. If mutual match occurs, triggers `MatchCelebrationDialog`.
   - **Super Like (Star button):** Consumes super-like token and triggers instant notification.
4. **Transition to Chat:** Tapping "Send Message" on `MatchCelebrationDialog` or inside `ProfileDetailScreen` pushes `RouteNames.individualChat` with `chatId` and partner details.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 2: Chats ➔ Individual Chat ➔ Calling / Safety / Planning
1. **Entry:** User navigates to `ChatListScreen` (Tab 1). Displays active matches carousel and recent conversations list.
2. **Action - Select Conversation:** Tapping a chat tile pushes `RouteNames.individualChat`.
3. **In-Chat Capabilities:**
   - **Voice Call:** Tapping the phone icon in header launches `RouteNames.voiceCall`.
   - **Video Call:** Tapping the video camera icon launches `RouteNames.videoCall`.
   - **Date Planner:** Tapping the header popup ➔ "Date Planner" pushes `RouteNames.datePlanner` with partner pre-populated.
   - **Discreet Exit:** Tapping header popup ➔ "Discreet Exit" instantly transforms the screen into the weather disguise (`RouteNames.discreetExit`).
   - **Partner Profile:** Tapping the header avatar or "View Profile" opens `RouteNames.profileDetail`.
   - **Report/Block:** Tapping "Block & Report" opens `RouteNames.reportUser`, records block in database, and returns to `ChatListScreen`.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 3: VYOM AI ➔ Wingman Advice ➔ Bio Optimization
1. **Entry:** User opens `VyomAiScreen` (Tab 2).
2. **Action - Wingman Advice:**
   - User taps "Ask Wingman AI" ➔ Pushes `RouteNames.aiChatAssistant`.
   - Conversational AI provides dating tips, profile analysis, and conversation starters.
   - Prompts include "Copy to Clipboard" with one-tap transfer to active chat drafts.
3. **Action - Bio Optimizer:**
   - User taps "Bio Optimizer" ➔ Pushes `RouteNames.aiProfileOptimizer`.
   - AI evaluates existing user bio, generates 3 styled variations (Witty, Sophisticated, Direct), and provides an "Apply to Profile" action updating user state directly.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 4: Community ➔ Discovery ➔ Discussions ➔ RSVP Events
1. **Entry:** User navigates to `CommunityScreen` (Tab 3).
2. **Action - Category Browsing:** Horizontal chips filter feed (Travel, Lifestyle, Fitness, Tech, Arts, Music).
3. **Action - Community Hub:** Tapping any community card (e.g., "Delhi Weekend Hikers") pushes `RouteNames.communityDetail`.
4. **Action - Event Participation:**
   - Tapping an event thumbnail opens `RouteNames.eventDetail`.
   - User taps "RSVP" ➔ Updates attendee count, adds event to device calendar, and updates community activity ledger.
5. **Action - Create Discussion:**
   - User taps floating action button ➔ Opens `CreatePostSheet`.
   - Allows text, photo, poll, or event creation; publishing instantly inserts post at top of feed.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 5: Vibe ➔ Video Feed ➔ Creator Profile ➔ Video Upload
1. **Entry:** User switches to `VibeScreen` (Tab 4). Fullscreen short-form vertical video feed plays with auto-scroll.
2. **Action - Video Interaction:** Like, comment sheet, share, and audio track exploration.
3. **Action - Creator Profile:** Tapping creator avatar pushes `RouteNames.profileDetail`.
4. **Action - Post Vibe:**
   - User taps floating camera upload button ➔ Pushes `RouteNames.videoUpload`.
   - Camera/gallery selector lets user trim video, add caption, apply music tag, and publish directly to Vibe reel.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 6: Profile ➔ Customization ➔ Growth ➔ Settings & Subscriptions
1. **Entry:** User taps top-right header avatar across any tab ➔ Opens `ProfileScreen`.
2. **Sub-Flows:**
   - **Edit Profile:** Tapping "Edit" pushes `RouteNames.editProfile` (photos, bio, prompts).
   - **Profile Management:** Tapping "Manage" pushes `RouteNames.profileManagement` (voice prompt recording, preview playback, order).
   - **Chemistry Quiz:** Tapping "Chemistry Quiz" pushes `RouteNames.chemistryQuiz` to refine match algorithm.
   - **Personality Archetype:** Tapping "Personality Archetype" pushes `RouteNames.personalityIntro` -> `RouteNames.personalityQuestions` -> `RouteNames.personalityResult`.
   - **Settings:** Tapping the gear icon opens `RouteNames.settings`:
     - **Privacy:** `RouteNames.privacySettings` & `RouteNames.blockedUsers`.
     - **Notifications:** `RouteNames.notificationSettings`.
     - **Subscriptions:** `RouteNames.subscriptionPlans` & `RouteNames.eliteMembership`.
     - **Experiences:** `RouteNames.experiencesHub`.
     - **Account Deletion / Logout:** Integrated with Supabase auth teardown.
- **Connectivity Status:** `FULLY CONNECTED`

---

### Journey 7: Authentication ➔ 17-Step Onboarding ➔ Main Shell
1. **Entry:** Unauthenticated state renders `SplashScreen` ➔ `AuthScreen`.
2. **Sign Up:** User authenticates via Google OAuth, Email OTP, or Phone OTP.
3. **Onboarding Pipeline:** If profile is incomplete, user is routed to `OnboardingFlowScreen`:
   - Step 1: Welcome & Community Guidelines
   - Step 2: First Name
   - Step 3: Birthday & Age Verification
   - Step 4: Gender & Pronouns
   - Step 5: Orientation & Match Preferences
   - Step 6: Dating Intentions (Long-term, Casual, Friendship)
   - Step 7: Location & Distance Radius
   - Step 8: Photos & Media Upload (Minimum 2 photos enforced)
   - Step 9: Bio & Headline
   - Step 10: Personality & Interests Selector
   - Step 11: Lifestyle & Habits (Drinking, Smoking, Pets, Workout)
   - Step 12: Work & Education
   - Step 13: Prompt Answers (Audio / Text)
   - Step 14: Safety Guidelines & Verification
   - Step 15: AI Wingman Introduction
   - Step 16: Notification Permissions
   - Step 17: Completion & Launch
4. **Main Transition:** Finishing Step 17 triggers `Navigator.pushNamedAndRemoveUntil(context, RouteNames.main, (r) => false)`, dropping the onboarding stack and opening `DiscoverScreen`.
- **Connectivity Status:** `FULLY CONNECTED`

---

## 3. Cross-Feature Connectivity Matrix

| Source Feature | Target Feature | Routing Mechanism | Verified |
|---|---|---|---|
| Discover | Profile | `Navigator.pushNamed(RouteNames.profileDetail)` | YES |
| Discover | Chat | Match Celebration CTA ➔ `RouteNames.individualChat` | YES |
| Discover | Vibe | Quick Explore Chip ➔ `RouteNames.vibe` | YES |
| Discover | Experiences | Quick Explore Chip ➔ `RouteNames.experiencesHub` | YES |
| Chat | Call | Header Phone Icon ➔ `RouteNames.voiceCall` | YES |
| Chat | Date Planner | More Menu ➔ `RouteNames.datePlanner` | YES |
| Chat | Safety / Exit | More Menu ➔ `RouteNames.discreetExit` | YES |
| Vyom AI | Profile | Bio Optimizer ➔ `RouteNames.editProfile` | YES |
| Community | Search | Header Search Icon ➔ `RouteNames.search` | YES |
| Profile | Settings | Header Gear Icon ➔ `RouteNames.settings` | YES |
| Settings | Experiences | Ecosystem Tile ➔ `RouteNames.experiencesHub` | YES |
| SoulMatch | Blind Dating | Mode Card ➔ `RouteNames.blindMatch` | YES |
| SoulMatch | Preferences | Tune Icon ➔ `RouteNames.soulmatchPreferences` | YES |

---

## 4. Overall Connectivity Score

**100% of major and auxiliary user journeys are fully connected, bidirectional, and verified.**

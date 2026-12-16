# VYOM — Screen Navigation Map & Routing Architecture

**Product:** VYOM — AI-Powered Dating & Compatibility App  
**Router:** Named Declarative Routes (`RouteNames` & `AppRoutes`)

---

## 1. Top-Level App Navigation Diagram

```mermaid
flowchart TD
    A[Launch / Welcome Screen] -->|Authenticated| B[Main Shell Bottom Nav]
    A -->|Unauthenticated| C[Email / Google Sign-In]
    C -->|Success| B

    B --> D1[Tab 0: Discover]
    B --> D2[Tab 1: Community & Circles]
    B --> D3[Tab 2: Vyom AI Lounge]
    B --> D4[Tab 3: Messages & Chats]
    B --> D5[Tab 4: Profile & Account]

    D1 --> F1[Discovery Filters Sheet]
    D1 --> F2[Candidate Profile Detail]
    F2 --> F3[Question Before Like]

    D3 --> I1[SoulMatch Home]
    D3 --> I2[Synastry Radar Chart]
    D3 --> I3[Match Comparison]
    D3 --> I4[Slow Dating Sanctuary]
    D3 --> I5[AI Wingman Assistant]
    D3 --> I6[AI Profile Optimizer]

    D4 --> C1[Individual Chat]
    C1 --> C2[1-on-1 HD Video Call]
    C1 --> C3[Conversation Games]

    D5 --> P1[Ecosystem Hub]
    D5 --> P2[Personality Quiz & Results]
    D5 --> P3[Date Memory Journal]
    D5 --> P4[Shared Travel Wishlist]
    D5 --> P5[5 Love Languages]
    D5 --> P6[VIP Concierge]
    D5 --> P7[Trust & Safety Center]
    D5 --> P8[Settings & Auth Management]
```

---

## 2. Complete Routes Directory

| Route Constant | Path | Target Screen Widget | Navigation Source |
|---|---|---|---|
| `RouteNames.welcome` | `/` | `WelcomeScreen` | Initial Route (if unauthenticated) |
| `RouteNames.createProfileWizard` | `/create-profile-wizard` | `CreateProfileWizardScreen` | Onboarding Wizard / Sign-Up / Profile Edit |
| `RouteNames.mainShell` | `/main` | `MainShellScreen` | Initial Route (if authenticated) / After Login |
| `RouteNames.discover` | `/discover` | `DiscoverScreen` | Main Shell Tab 0 |
| `RouteNames.profileDetail` | `/profile/detail` | `ProfileDetailScreen` | Discover Cards, Match Previews |
| `RouteNames.questionBeforeLike` | `/connections/question-before-like` | `QuestionBeforeLikeScreen` | Profile Action / Like prompt |
| `RouteNames.soulmatchHome` | `/soulmatch` | `SoulMatchHomeScreen` | AI Lounge / Profile Quick Link |
| `RouteNames.chemistryRadar` | `/soulmatch/radar` | `ChemistryRadarScreen` | SoulMatch Home / Profile Synastry |
| `RouteNames.matchComparison` | `/soulmatch/comparison` | `MatchComparisonScreen` | SoulMatch Candidate Card |
| `RouteNames.soulmatchPreferences` | `/soulmatch/preferences` | `SoulMatchPreferencesScreen` | SoulMatch Top Action |
| `RouteNames.slowDating` | `/soulmatch/slow-dating` | `SlowDatingScreen` | SoulMatch Banner / Experiences Hub |
| `RouteNames.personalityIntro` | `/personality/intro` | `PersonalityAssessmentIntroScreen` | Profile Archetype Card |
| `RouteNames.personalityQuiz` | `/personality/quiz` | `PersonalityQuizFlowScreen` | Assessment Intro CTA |
| `RouteNames.personalityResults` | `/personality/results` | `PersonalityResultsScreen` | Quiz Completion / Profile |
| `RouteNames.speedDating` | `/connections/speed-dating` | `SpeedDatingScreen` | Connections Ecosystem Hub |
| `RouteNames.blindMatch` | `/connections/blind-match` | `BlindMatchScreen` | Connections Hub |
| `RouteNames.mysteryMatch` | `/connections/mystery-match` | `MysteryMatchScreen` | Connections Hub |
| `RouteNames.doubleDate` | `/connections/double-date` | `DoubleDateScreen` | Connections Hub |
| `RouteNames.profileStories` | `/connections/stories` | `ProfileStoriesScreen` | Discover Top Bar Story Circles |
| `RouteNames.secretCrush` | `/connections/secret-crush` | `SecretCrushScreen` | Connections Hub / Settings |
| `RouteNames.travelMode` | `/connections/travel-mode` | `TravelModeScreen` | Discovery Filters / Profile |
| `RouteNames.aiAssistant` | `/chat/ai-assistant` | `AiChatAssistantScreen` | Chat List Top Card / AI Lounge |
| `RouteNames.aiOptimizer` | `/chat/ai-optimizer` | `AiProfileOptimizerScreen` | Profile Edit Screen |
| `RouteNames.videoCall` | `/chat/video-call` | `VideoCallScreen` | Individual Chat Video Action |
| `RouteNames.conversationGames` | `/chat/conversation-games` | `ConversationGamesScreen` | Individual Chat Game Action |
| `RouteNames.dateJournal` | `/experiences/journal` | `DateJournalScreen` | Experiences Hub / Profile |
| `RouteNames.travelWishlist` | `/experiences/travel-wishlist` | `TravelWishlistScreen` | Experiences Hub / Profile |
| `RouteNames.loveLanguages` | `/experiences/love-languages` | `LoveLanguagesScreen` | Experiences Hub / Profile |
| `RouteNames.concierge` | `/experiences/concierge` | `ConciergeScreen` | Experiences Hub / Profile |
| `RouteNames.experiencesHub` | `/experiences/hub` | `ExperiencesHubScreen` | Profile Quick Banner / AI Lounge |
| `RouteNames.videoVerification` | `/safety/video-verification` | `VideoVerificationScreen` | Trust Center / Profile Verification |
| `RouteNames.safetyCompanion` | `/safety/companion` | `SafetyCompanionScreen` | Trust Center / Active Date |
| `RouteNames.trustCenter` | `/safety/trust-center` | `TrustCenterScreen` | Profile Security Link |
| `RouteNames.trustedContacts` | `/safety/trusted-contacts` | `TrustedContactsScreen` | Trust Center Action |
| `RouteNames.reportUser` | `/safety/report-user` | `ReportUserScreen` | Chat Options / Profile Options |
| `RouteNames.privacyCenter` | `/safety/privacy-center` | `PrivacyCenterScreen` | Settings Security Option |
| `RouteNames.subscriptionTiers` | `/subscription/tiers` | `SubscriptionTiersScreen` | Profile Elite Card |
| `RouteNames.notifications` | `/notifications` | `NotificationsScreen` | App Bar Bell Icon |
| `RouteNames.helpCenter` | `/help` | `HelpCenterScreen` | Settings Help & FAQ Option |
| `RouteNames.search` | `/search` | `UniversalSearchScreen` | App Bar Search Icon |
| `RouteNames.circleDetail` | `/community/circle-detail` | `CircleDetailScreen` | Community Circles List |
| `RouteNames.createPost` | `/community/create-post` | `CreatePostScreen` | Circle Detail FAB |
| `RouteNames.settings` | `/settings` | `SettingsScreen` | Profile Gear Icon |

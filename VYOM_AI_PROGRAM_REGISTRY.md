# VYOM AI Program Registry (P01–P20)

All 20 intelligence programs are registered in `VyomAiCore.registry` (`lib/core/ai/vyom_ai_core.dart`) and implemented in `VyomIntelligencePrograms` (`lib/core/ai/vyom_intelligence_programs.dart`).

| ID | Enum | Program Name | Consent Default | Status / Notes |
|---|---|---|---|---|
| P01 | `personalityIntelligence` | Personality Intelligence | ON | Active |
| P02 | `adaptiveProfiling` | Adaptive Profiling | ON | Active (toggled in Settings) |
| P03 | `neuralCompatibility` | Neural Compatibility | ON | Active; marks score `provisional` when interests are empty |
| P04 | `behaviourLearning` | Behaviour Learning | OFF | Consent-gated (toggled in Settings) |
| P05 | `conversationIntelligence` | Conversation Intelligence | ON | Calls `ai-wingman` Edge Function; returns `blockedProvider` if `GEMINI_API_KEY` missing |
| P06 | `interestGraph` | Interest Graph | ON | Active |
| P07 | `smartEngagement` | Smart Engagement | ON | Active |
| P08 | `trustSafetyIntelligence` | Trust & Safety Intelligence | ON | Active scam/OTP/bank-transfer pattern screening |
| P09 | `profileQualityIntelligence` | Profile Quality Intelligence | ON | Active; wired to `ProfileScreen` |
| P10 | `preferenceEvolution` | Preference Evolution | ON | Active |
| P11 | `aiDiscoveryCurator` | AI Discovery Curator | ON | Active (toggled in Settings) |
| P12 | `aiProfileAssistant` | AI Profile Assistant | ON | Active; wired to `AiService` |
| P13 | `userIntelligenceDashboard` | User Intelligence Dashboard | ON | Active |
| P14 | `user360Intelligence` | User 360 Intelligence | ON | Active |
| P15 | `voicePersonalityAssistant` | Voice Personality Assistant | OFF | Consent-gated (toggled in Settings) |
| P16 | `aiDatePlanner` | AI Date Planner | ON | Active |
| P17 | `weeklyConnectionChallenges` | Weekly Connection Challenges | ON | Active; wired to `DiscoverScreen` |
| P18 | `aiAdaptiveQuestions` | AI Adaptive Questions | ON | Active |
| P19 | `socialExperiences` | Social Experiences | ON | Active; uses `fetchCommunityEvents`, returns provisional if empty |
| P20 | `personalDataTransparency` | Personal Data Transparency | ON | Active; wired to `PrivacyCenterScreen` JSON export |

# VYOM Architecture

## Overview
VYOM is a Flutter Android application backed by Supabase (PostgreSQL + Auth + Storage + Edge Functions) and Cloudflare R2 media CDN (`https://cdn.mygopal.in`).

## Layer Structure
1. **Presentation (`lib/features/`)**
   - `MainShell` (`lib/features/main_shell.dart`): `SafeArea` + `IndexedStack` hosting 6 primary tabs:
     - `0`: `DiscoverScreen` (Multi-category discovery hub + left Drawer)
     - `1`: `ExploreScreen` (Social media feed)
     - `2`: `ChatsScreen` (Conversations & realtime 1:1 messaging)
     - `3`: `VyomAiScreen` (Central AI assistant hub)
     - `4`: `CommunityScreen` (Circles, discussions, polls, events)
     - `5`: `VibeScreen` (Full-screen vertical short-video feed via `video_player`)
   - Profile remains in the top-right AppBar (`RouteNames.profile`).

2. **Central VYOM AI Core (`lib/core/ai/`)**
   - `ai_contracts.dart`: `AiProgramId` (20 programs), `AiProgramConfig`, `AiResult<T>`, `AiProvider`, `AiCapabilityStatus` (`active`, `provisional`, `consentRequired`, `blockedProvider`, `rateLimited`, `error`).
   - `ai_consent_manager.dart`: `AiConsentManager` singleton persisting per-program consent in `SharedPreferences` and syncing with Supabase.
   - `ai_providers.dart`: `SupabaseEdgeAiProvider` calling `ai-wingman` Edge Function without fabricating responses on failure.
   - `vyom_ai_core.dart`: `VyomAiCore` registry, consent gating, and per-minute rate limiting (20/min).
   - `vyom_intelligence_programs.dart`: `VyomIntelligencePrograms` implementing P01–P20.

3. **Data & Services (`lib/core/services/`)**
   - `DatabaseService`: Supabase PostgreSQL & Storage client (`profiles`, `barg_posts`, `barg_profiles`, `conversations`, `messages`, `communities`, `community_events`, `community_posts`, `swipes`, `verification-docs` bucket).
   - `AiService`: Routes AI calls through `VyomIntelligencePrograms` (P05 & P12).
   - `AuthService` & `ProfileService`: Session management and structured profile state.

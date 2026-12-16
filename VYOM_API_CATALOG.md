# VYOM API & Service Catalog

## `DatabaseService` (`lib/core/services/database_service.dart`)
- `fetchDiscoverProfiles()` — Queries `profiles` with `barg_*` fallbacks.
- `recordSwipe({required String targetId, required String action})` — Persists swipe decisions.
- `fetchConversations()` / `fetchMessages(String conversationId)` / `sendMessage(...)` — Chat threads and messages.
- `fetchBargPosts({int limit = 50})` / `fetchBargProfiles({int limit = 50})` / `extractBargMedia(Map)` — BARG creator & post integration.
- `fetchCommunities({int limit = 20})` — Live community circles.
- `fetchCommunityEvents({int limit = 20})` — Live community & VIP events.
- `fetchCommunityPosts([String? circleName])` / `createCommunityPost(...)` — Community feed read/write.
- `submitVerificationMedia(...)` — Uploads selfie/video bytes to `verification-docs` bucket and updates `profiles.is_verified`.
- `activateVipTier(String tierName)` — Tier activation helper (gated behind billing).
- `fetchDateJournals()` / `addDateJournal(...)`, `fetchTravelWishlists()` / `addTravelDestination(...)`, `fetchTrustedContacts()` / `addTrustedContact(...)`, `fetchSecretCrushes()` / `addSecretCrush(...)` / `removeSecretCrush(...)`.
- `submitUserReport(...)`, `deleteCurrentUserAccount()`.

## `AiService` (`lib/core/services/ai_service.dart`)
- `generateConversationCoach(...)` — Delegates to `VyomIntelligencePrograms.instance.generateConversationCoach()` (P05).
- `suggestProfileImprovements(...)` — Delegates to `VyomIntelligencePrograms.instance.suggestProfileImprovements()` (P12).

## Edge Functions (`supabase/functions/`)
- `ai-wingman/index.ts` — Calls Gemini 1.5 Flash using `GEMINI_API_KEY` environment secret.

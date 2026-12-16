# VYOM — Final Open Findings

**Verification Date:** December 7, 2026  

| Finding ID | Severity | Description | Files Affected | Fix Status | Verification Status | Remaining Action | Release Impact |
|---|---|---|---|---|---|---|---|
| `P1-10` | **P1** | Duplicate `202612030001` migration prefix | `202612030001_chat_partner_profiles_rpc.sql`, `202612030001_fix_personality_source_answers_hash_default.sql` | **BLOCKED BY ENVIRONMENT** | **BLOCKED BY ENVIRONMENT** | Query remote `schema_migrations` on staging/prod & reconcile safely | **Blocker** for `supabase db push` |
| `P1-09`, `RLS-02`, `RLS-03`, `RLS-04`, `TEST-01` | **P1/P2** | Storage `photos` DELETE, `community_messages` active status, `stories` privacy/incognito/suspension, `chat-media` block check | `202612071006_batch_a_rls_and_storage_remediation.sql`, `batch2_authorization.test.sql` | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** | **BLOCKED BY ENVIRONMENT** | Execute 112 pgTAP assertions on staging PostgreSQL | **Blocker** until staging pgTAP passes |
| `EDGE-01`, `EDGE-02` | **P2** | Edge Function CORS, body caps, rate limits, Gemini header & XML escaping | `supabase/functions/_shared/security.ts`, `202612071007`, 4 Edge Functions | **FIXED IN SOURCE — RUNTIME NOT VERIFIED** | **PARTIALLY FIXED** (Node 6/6 pass; Deno blocked) | Run Deno checks & staging integration tests | **Blocker** until Deno runtime verified |
| `P0-03` | **P0** | Play Billing / paid subscriptions | `billing_service.dart`, `verify-play-purchase/index.ts` | **DEFERRED — NON-BLOCKING** (Option B Free-Only active) | **FIXED AND VERIFIED** (Free-Only) | Keep Option B for initial launch; enable Option A later | **Non-blocking** under Option B |
| `P1-11` | **P1** | `DatabaseService` monolith (`~4,920` lines) | `database_service.dart`, `nearby_discovery_repository.dart`, `trust_safety_repository.dart` | **PARTIALLY FIXED** (2/9 domains extracted) | **FIXED AND VERIFIED** (2 domains) | Extract remaining 7 domains post-release | **Deferred — Non-blocking** |
| `UI-01` | **P2** | Hardcoded `Colors.white`/`Colors.black` (573 occurrences, mostly overlays) | `lib/features/**` | **PARTIALLY FIXED** | **PARTIALLY FIXED** | Audit remaining non-overlay screens post-release | **Deferred — Non-blocking** |

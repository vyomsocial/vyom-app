# VYOM — Batch B Completion Report

**Date:** December 7, 2026  
**Batch:** Batch B — Edge Function Security  

## 1. Findings Addressed
- `EDGE-01`:
  - Replaced `"Access-Control-Allow-Origin": "*"` in `supabase/functions/call-turn-credentials/index.ts` with allowlist-based `buildCorsHeaders` (`ALLOWED_ORIGINS` / `ALLOWED_ORIGIN`, `Vary: Origin`).
  - Added pre-parse byte-size validation (`readJsonBodyWithLimit`) to `ai-wingman`, `verify-play-purchase`, and the rotator path of `call-turn-credentials`.
  - Added per-user server-side rate limiting (`vyom_check_edge_rate_limit_v1` in `supabase/migrations/202612071007_batch_b_edge_rate_limits.sql`) across `call-turn-credentials` (20/60s), `ai-wingman` (30/60s), `verify-play-purchase` (10/60s), and `send-incoming-call-notification` `dismiss` (10/60s).
- `EDGE-02`:
  - Moved Gemini API key in `supabase/functions/ai-wingman/index.ts` from URL query string (`?key=...`) to the `x-goog-api-key` HTTP header.
  - Applied `escapeXmlDelimiters` to `<user_context>` and `<user_prompt>` inputs to prevent closing-tag prompt injection.

## 2. Files Changed
- `supabase/functions/_shared/security.ts` (new)
- `supabase/functions/_shared/security.test.mjs` (new)
- `supabase/migrations/202612071007_batch_b_edge_rate_limits.sql` (new)
- `supabase/functions/call-turn-credentials/index.ts`
- `supabase/functions/ai-wingman/index.ts`
- `supabase/functions/verify-play-purchase/index.ts`
- `supabase/functions/send-incoming-call-notification/index.ts`

## 3. Verification & Status
- `node --test supabase/functions/_shared/security.test.mjs`: Executed with Node `v24.19.0`.
- Full Deno Edge Function runtime & `vyom_check_edge_rate_limit_v1` DB execution: **NOT VERIFIED AT RUNTIME** (`deno`, `psql`, `supabase` unavailable locally).

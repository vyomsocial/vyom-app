# VYOM — Edge Functions Final Verification

**Verification Date:** December 7, 2026  
**Deno Runtime Status:** **BLOCKED BY ENVIRONMENT** (`deno` is not installed locally)  
**Node Unit Test Status:** **PASS (6/6)**

## 1. Source Verification Across All Edge Functions
- `supabase/functions/_shared/security.ts`: Allowlist CORS (`buildCorsHeaders`, `Vary: Origin`), pre-parse byte limits (`readJsonBodyWithLimit`), and XML delimiter escaping (`escapeXmlDelimiters`).
- `supabase/functions/call-turn-credentials/index.ts`: Allowlist CORS, 1024-byte cap on both user & rotator paths, JWT auth, `calls` participant check, per-user rate limit (`20/60s`).
- `supabase/functions/ai-wingman/index.ts`: `16384`-byte cap, per-user rate limit (`30/60s`), `x-goog-api-key` header (no key in URL), `escapeXmlDelimiters`.
- `supabase/functions/verify-play-purchase/index.ts`: `4096`-byte cap, per-user rate limit (`10/60s`), `503` Play Billing unconfigured guard.
- `supabase/functions/send-incoming-call-notification/index.ts`: `vyom_claim_call_push_notification_v1` for `notify`, per-user rate limit (`10/60s`) for `dismiss`.
- `supabase/functions/delete-account/account_deletion.ts`: Safe path-segment checks, legacy `profile-photos/chat/chat_<uid>_*` cleanup, storage/token cleanup before `auth.admin.deleteUser`.

## 2. Automated Node Test Results
- `node --test supabase/functions/delete-account/account_deletion.test.mjs supabase/functions/_shared/security.test.mjs`: **Exit `0`** (**6 passed, 0 failed**).
- Note: Node tests do not substitute for Deno runtime & staging integration verification.

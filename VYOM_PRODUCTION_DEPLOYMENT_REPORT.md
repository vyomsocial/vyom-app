# VYOM Production Deployment Report

**Date:** 2026-12-09  
**Target:** Supabase project `rfqfydxhdubkdyzisgih`, Dashboard branch `main`  
**Deployment status:** **BLOCKED — no production changes applied.**

## Completed preflight

- Confirmed project identity in the Supabase Dashboard.
- Ran read-only production queries. Latest recorded migration is `20261130054900 vyom_realtime_chat`; duplicate version `202612030001` is not recorded.
- Confirmed live call tables/RPCs are absent. `get_chat_partner_profiles_v1(uuid[])` exists and `personality_profiles.source_answers_hash` already defaults to `''::text`.
- Confirmed production currently lists five Edge Functions: `ai-wingman`, `delete-account`, `export-account-data`, `identity-verification`, and `r2-media`. The local call functions `call-turn-credentials` and `send-incoming-call-notification` are not deployed.
- Confirmed production has admin/report tables with RLS enabled; separate Admin Panel source/hosting configuration is absent from the workspace.
- No backup/restore check, migration dry-run, function deploy, SQL write, hosting deploy, or app distribution was performed.

## Blocking conditions

1. Duplicate local migration prefix `202612030001` remains unresolved. The corresponding schema effects exist, but no history row exists. The older chat RPC file is superseded by later block-aware migrations; simply moving it to a newer timestamp could restore weaker behavior.
2. `supabase/config.toml` is absent. `npx.cmd supabase@latest migration list --linked` produced no output for about 25 seconds and was interrupted (exit 1); migration-list/dry-run status is NOT VERIFIED. The PowerShell `npx` shim itself was blocked by execution policy. A previously used local access token returned HTTP 401; no token was printed.
3. Required custom secrets are absent per the last verified Dashboard secret-name inspection: `METERED_APP_DOMAIN`, `METERED_SECRET_KEY`, `TURN_ROTATOR_SECRET`, and `FIREBASE_SERVICE_ACCOUNT_JSON`. No secret values were read or copied.
4. TURN rotation additionally needs verified Vault entries, scheduler/network extensions, an initial cache warm-up, and endpoint smoke tests.
5. Admin Panel repository and hosting provider are not present; deployment target and URL cannot be established.
6. No staging verification or backup/restore evidence is available.

## Deployment ledger

| Component | Local change/source | Production state | Deployment result |
|---|---|---|---|
| Flutter call client | Existing WebRTC/FCM implementation | Depends on absent production call backend | NOT DEPLOYED |
| Database | 47 local migrations, including call and age-gate changes | Live migration ledger ends at `20261130054900` | NOT DEPLOYED |
| Calling Edge Functions | Both functions exist locally | Both absent from live list | NOT DEPLOYED |
| Admin Panel | No local source | No verified hosting target | NOT DEPLOYED |
| Android release | Existing signed APK predates the latest source edits; no artifact was rebuilt in this pass | No Play upload performed | NOT DEPLOYED |

## Next safe release sequence

Reconcile migration history from a controlled backup/staging environment; restore verified CLI access and project config; verify the exact required secret names through the Dashboard; deploy only reviewed migrations/functions; verify schema/RLS and authenticated/unauthenticated endpoints; configure TURN rotation and warm cache; then run two-account/two-device voice and video smoke tests. Admin Panel work requires its source repository and verified hosting target. No release is declared successful.

## Follow-up verification — 2026-12-09 15:21 UTC

- `flutter pub get`: exit 0.
- `flutter test --no-pub --concurrency=1`: exit 0, 171 passed.
- Edge Function Node tests: exit 0, 6 passed.
- Final post-logo `flutter analyze --no-pub`: interrupted after an unusually long run with no diagnostics; **NOT VERIFIED**.
- No database, Edge Function, secret, Admin Panel, or app-store deployment occurred. The Dashboard page recheck timed out; the last successful observation still records an expired session.
- The source tree still has two local migration files with version prefix `202612030001`; no migration history was edited.

The release gate remains blocked. See [VYOM_FINAL_RELEASE_READINESS_REPORT.md](./VYOM_FINAL_RELEASE_READINESS_REPORT.md) and [VYOM_FINAL_OPEN_ISSUES.md](./VYOM_FINAL_OPEN_ISSUES.md) for the final evidence and closure conditions.

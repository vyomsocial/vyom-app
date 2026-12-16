# VYOM Calling Production Deployment Report

**Date:** 2026-12-09  
**Verdict:** **BLOCKED — no production database or Edge Function changes were applied.**

The owner authorized deployment. Preflight inspection found missing calling infrastructure, missing provider secrets, a local migration-version conflict, and expired deployment authentication. No partial call backend was deployed.

## 1. Target and authentication

| Check | Status | Evidence |
| --- | --- | --- |
| Project identity | PASS | The user-provided Supabase Dashboard showed project `Vyom`, ref `rfqfydxhdubkdyzisgih`, branch `main`, status Healthy. |
| Production designation | PASS (user-directed) | The owner identified the shared project as the live production target. The Dashboard only labels its branch `main`; it does not display a separate production environment label. |
| Dashboard authentication | BLOCKED | Dashboard access worked for read-only inspection, then the Dashboard reported “Session expired” and required sign-in again. |
| CLI authentication | NOT VERIFIED | `npx supabase@latest --version` returned version `3.5.0` (exit code 0). `projects list` produced no project output and was interrupted. A read-only Management API request using the local access-token environment value returned HTTP 401 `Invalid access token`; no credential was printed. |
| Local Supabase config/link | BLOCKED | `supabase/config.toml` is absent, and the project directory has no verified CLI link to this ref. |

## 2. Production migration reconciliation

The Dashboard migration ledger showed `20261130054900 vyom_realtime_chat` as its latest migration. A read-only query for versions `>= 20261201000000` returned zero rows. Therefore none of the local December call migrations is recorded as applied.

Read-only schema inspection confirmed:

- `public.conversations`, `public.profiles`, and `public.explore_user_controls` exist; `conversations` has `id`, `participant_a`, and `participant_b` with the expected types.
- `public.calls`, `public.call_push_tokens`, and `public.turn_credential_cache` are missing.
- These functions are missing: `vyom_start_call_v1`, `vyom_update_call_status_v1`, `vyom_register_call_push_token_v1`, the TURN rotation lease/result/release RPCs, and `vyom_check_edge_rate_limit_v1`.

Calling-related local migrations that need a dependency-aware plan include:

1. `202612050001_one_to_one_calls.sql`
2. `202612050002_metered_turn_credentials.sql`
3. `202612050003_call_enforcement_and_push.sql`
4. `202612050004_turn_rotation_control.sql`
5. `20261205161600_p0_chat_block_authorization.sql` — supplies `vyom_lock_user_pair_v1` and block-aware authorization used by call enforcement.
6. `20261205190000_reconcile_call_realtime_policies.sql`
7. `202612071002_batch_b_calling_and_fcm.sql` — tightens call authorization and push-token ownership.
8. `202612071007_batch_b_edge_rate_limits.sql` — supplies the rate-limit RPC used by Edge Functions.

`202612061001_batch2_authorization_and_discover_pagination.sql` also updates the authorization helper but includes discovery pagination changes. It must not be pushed wholesale as a call-only change without an explicit dependency review.

The local migrations also contain two files with the same version `202612030001`:

- `202612030001_chat_partner_profiles_rpc.sql`
- `202612030001_fix_personality_source_answers_hash_default.sql`

That version is not present in the remote ledger, but it remains a local conflict for normal CLI migration planning. The CLI migration list and dry-run could not be completed. I did not rewrite migration files, run SQL manually in production, or alter `supabase_migrations` history.

## 3. Edge Functions and required secrets

The production Dashboard listed five deployed functions: `ai-wingman`, `delete-account`, `export-account-data`, `identity-verification`, and `r2-media`.

Both required calling functions are absent:

- `call-turn-credentials`
- `send-incoming-call-notification`

The Dashboard’s custom-secret list did not contain the required names:

- `METERED_APP_DOMAIN`
- `METERED_SECRET_KEY`
- `TURN_ROTATOR_SECRET`
- `FIREBASE_SERVICE_ACCOUNT_JSON`

The local calling setup also requires Vault entries for the TURN function URL and rotator secret, a scheduled credential rotation, and an initial cache warm-up. Those were not configured or verified. The function source imports `../_shared/security.ts`, so deployment must include that shared module. No secrets or secret values were copied into this report.

## 4. Flutter client compatibility

The local call controller invokes `vyom_start_call_v1` and `call-turn-credentials`; the local notification flow uses `send-incoming-call-notification`. Those names match the local SQL and Edge Function source. Production lacks the matching database objects and both call functions, so live compatibility is **NOT VERIFIED**.

## 5. Verification results

| Check | Status | Result |
| --- | --- | --- |
| Supabase CLI version | PASS | `npx supabase@latest --version`, exit code 0, version `3.5.0`. |
| Supabase CLI project list | NOT VERIFIED | No project output; command was interrupted after waiting. |
| Remote migration list / dry-run | NOT VERIFIED | CLI project authentication/link was not available. |
| Remote schema inspection | PASS | Dashboard SQL Editor read-only queries confirmed the missing call objects and existing conversation prerequisites above. |
| Edge Function deployment status | PASS | Dashboard listing confirmed both call functions are absent. |
| Required custom secret names | BLOCKED | Four required names are absent from the Dashboard custom-secret list. |
| `flutter test --no-pub test/batch_b_calling_fcm_test.dart` | NOT VERIFIED | Command was interrupted after more than 100 seconds without finishing; exit code 1 is the interruption result, not a test failure result. |
| `flutter analyze --no-pub` | NOT RUN | No source files were changed in this deployment attempt. |
| Deno checks | NOT RUN | No Edge Function was deployed. |
| Authenticated endpoint/RPC smoke tests | BLOCKED | Call tables/RPCs and call Edge Functions are absent; no controlled test accounts were used. |
| Two-device audio/video QA | NOT VERIFIED | No two-device test was run. |

## 6. Remaining blockers and next actions

1. Re-authenticate the Supabase Dashboard and establish a working CLI session linked to `rfqfydxhdubkdyzisgih`; do not send tokens or passwords in chat.
2. Add the four required function secrets through the Supabase Dashboard secret manager. Do not paste their values into chat or commit them.
3. Reconcile the un-applied duplicate migration version and produce a call-only migration plan with a successful dry-run. Preserve remote migration history.
4. Verify Vault, `pg_cron`, and `pg_net` prerequisites; configure TURN rotation and warm the cache after the schema and function deployment.
5. Deploy the call database migrations and both Edge Functions through the verified migration/deployment path, then run authenticated and unauthenticated smoke tests.
6. Complete a consenting two-device voice/video QA pass. API availability alone is not proof that calls work end-to-end.

**Final status:** Production calling remains **BLOCKED**. No production changes were made, and live voice/video calling is not claimed to work.

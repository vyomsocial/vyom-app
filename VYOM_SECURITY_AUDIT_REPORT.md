# VYOM Security Audit Report

**Date:** 2026-12-09  
**Scope:** Flutter client source, local environment-file handling, selected production RLS/grants, and calling deployment surface. This is a focused audit, not a full penetration test.

## Findings

| ID | Severity | Exact finding / root cause | Fix/action | Verification / deployment | Remaining risk |
|---|---|---|---|---|---|
| VY-SEC-01 | P2 | Local `.env` defines secret key settings, including Supabase service-role/secret settings and an OAuth secret. Values were deliberately not emitted. | `.gitignore` excludes `.env` and `.env.*`; source search found no service-role key literal in Flutter client code. | Name-only inspection; `.git` absent so committed history cannot be inspected. | Rotate any value previously committed/shared; secret exposure history is unknown. |
| VY-SEC-02 | P1 | Production call authorization tables/RPCs and two required call functions are missing. | No partial or insecure call path was deployed. | Production SQL and Dashboard function list confirm absence. | Calling and its authorization boundary are not available live. |
| VY-SEC-03 | P1 | Sampled admin tables have RLS enabled but not FORCE RLS and no direct table policies; admin API behavior was not tested. | No policy weakening/change; privileged RPCs sampled as service-role-only. | Read-only policy/grant metadata only. | Actual server endpoint authorization and service-role containment need review. |
| VY-SEC-04 | P1 | Live adult-eligibility gate was not verified; local adult-only migration is absent from the recorded production ledger. | No policy or age decision was changed. | Ledger query only; live helper/policy state not directly inspected. | Dating/social access safety remains NOT VERIFIED in production. |
| VY-SEC-05 | P2 | Supabase migration CLI authentication/configuration is unusable in this workspace. | No attempt was made to bypass it through manual production SQL. | `.env` token previously returned 401; config absent; `npx.cmd` migration-list attempt stalled and was interrupted. | Migration/apply history remains unaudited beyond read-only SQL. |

## Key controls observed

- Client Supabase URL, publishable key, and anon key are public client configuration; no service-role secret was found in Flutter source. Public keys still depend on correct RLS.
- `.env`, `.env.*`, keystores, and `key.properties` are ignored by `.gitignore`.
- Local call source uses authenticated RPCs and local SQL includes participant checks and restricted TURN cache grants; production call objects/functions are absent, so local controls do not protect a deployed call path.
- Production `user_reports` RLS only exposes reporter-owned insert/read policies in the sampled policy list.

## Credential rotation checklist

Do not paste credentials into chat or reports. If the local Supabase access token or any secret was previously committed, shared, or copied to an untrusted host, revoke/rotate it in its owning provider, update the protected runtime environment, and verify affected services. Do not rotate solely based on a key name in an ignored local `.env`; actual exposure has not been established. Required call-provider secrets are currently absent from the production project and must be provisioned through its secret manager before function deployment.

No full RLS matrix, penetration test, file-upload scanning test, token replay test, browser CSP review, or authenticated negative-permission suite was completed.

# VYOM Database and RLS Security Audit

**Date:** 2026-12-09  
**Target:** Supabase project `rfqfydxhdubkdyzisgih` (`main`)  
**Method:** Read-only SQL Editor inspection. No data or schema was modified.

## Production migration and call schema

- Latest migration recorded in `supabase_migrations.schema_migrations`: `20261130054900 vyom_realtime_chat`.
- Version `202612030001` is absent from the production ledger.
- `public.calls`, `public.call_push_tokens`, `public.turn_credential_cache`: all absent.
- Query for `vyom%call%`, `vyom%turn%`, and `vyom_check_edge_rate_limit_v1`: no matching public RPC names returned.
- `public.get_chat_partner_profiles_v1(uuid[])` exists; `personality_profiles.source_answers_hash` default is `''::text`. These effects exist despite no `202612030001` migration record, so history must not be inferred from schema alone.

## Admin/report table RLS snapshot

| Table | RLS | Force RLS | Policies observed |
|---|---:|---:|---|
| `admin_audit_logs` | enabled | no | none listed |
| `admin_role_assignments` | enabled | no | none listed |
| `admin_users` | enabled | no | none listed |
| `user_reports` | enabled | no | reporter INSERT and reporter SELECT policies |

Production includes admin RPCs such as `admin_dashboard_overview()`, `admin_member_directory(text,text,integer,integer)`, `admin_member_360(uuid)`, and `admin_list_feature_flags()`. The sampled admin RPC grants deny `anon` and `authenticated` execution and allow `service_role`; `admin_manage_community_member_v1(uuid,uuid,text)` is an exception intended for circle membership authorization and is defined locally with membership-role checks. Some feature-flag/premium operations are represented locally, but the base admin tables and production dashboard/member-directory RPC definitions were not found in this workspace's migrations.

## Migration conflict

Two local files have the same version prefix:

- `202612030001_chat_partner_profiles_rpc.sql`
- `202612030001_fix_personality_source_answers_hash_default.sql`

Production shows the relevant RPC and default already present but has no ledger row for that version. The first RPC is later refined by block-aware migrations. Renaming it to a later timestamp could replay older behavior over the newer definition, so the conflict remains unresolved pending a proper migration-history reconciliation and staging check. No migration was renamed, deleted, force-marked, or run manually.

## Findings

| ID | Severity | Finding / root cause | Fix/action | Validation/deployment | Risk |
|---|---|---|---|---|---|
| VY-CALL-01 | P1 | Production calling tables and RPCs are missing. | Local migrations remain the proposed implementation; deployment deferred. | Read-only production checks confirm absence. | Calls unavailable in production. |
| VY-DB-01 | P1 | Duplicate local migration version prevents safe migration planning. | Reviewed exact files and production state; no history repair applied. | Dashboard query confirms no matching ledger row and live schema already has both effects. | Future migration push remains blocked. |
| VY-ADMIN-02 | P1 | Production admin tables/RPCs are not defined by the local migration set. | Recorded schema drift; requires source-of-truth migrations or admin backend repo. | Read-only table/function/RLS metadata. | Reproducibility and authorization review incomplete. |
| VY-DB-02 | P2 | RLS is enabled but not forced on sampled admin tables; reports have reporter-only policies. | No policy changes made; owner/service-role access path must be reviewed in the actual admin service. | SQL metadata query only; no role-impersonation/RLS test executed. | Postgres/service-role bypass and admin API authorization are not verified. |

## Not verified

Full table-by-table RLS, Storage policies, foreign keys, indexes, constraints, blocked-user isolation, chat idempotency, historical post/Circle visibility, deletion cascades, and adult-eligibility policies were not exhaustively executed in this pass. The local adult-only migration is not recorded in the production ledger; direct live policy/RPC state was not checked, so live age-gate status remains **NOT VERIFIED**.

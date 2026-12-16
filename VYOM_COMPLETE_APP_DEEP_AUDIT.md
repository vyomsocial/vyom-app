# VYOM Complete App Deep Audit

**Audit date:** 2026-12-09  
**Target:** Supabase project `rfqfydxhdubkdyzisgih` (`main`), plus the Flutter workspace at `C:/Users/Administrator/Desktop/Vyom`  
**Scope:** Repository, local migrations/functions, focused app source checks, and read-only production metadata checks. No production writes were made.

## Architecture discovered

```mermaid
flowchart LR
  A[Flutter Android app<br/>26 feature domains] --> B[Supabase Auth]
  A --> C[Supabase PostgREST / RPC]
  A --> D[Supabase Realtime]
  A --> E[Supabase Storage]
  C --> F[(PostgreSQL + RLS)]
  D --> F
  A --> G[Firebase Cloud Messaging]
  A --> H[WebRTC calling client]
  H --> I[Metered TURN credentials<br/>Edge Function]
  G --> J[Incoming-call notification<br/>Edge Function]
  K[Admin Panel source] -. not present in workspace .-> L[Admin RPCs / role tables]
  L --> F
  M[Supabase Edge Functions] --> F
```

The workspace has one root Flutter project (`pubspec.yaml`), `lib/` with 225 Dart files across 26 feature directories, 40 Dart test files, 47 SQL migrations, and local Edge Function source. No separate Admin Panel source, `package.json`, or `supabase/config.toml` was found. The root folder is not a Git checkout, so branch/commit provenance and tracked-file history cannot be verified.

## Findings and before/after status

| ID | Severity | Finding / root cause | Fix or action | Verification / deployment | Remaining risk |
|---|---|---|---|---|---|
| VY-CALL-01 | P1 | Production lacks `calls`, `call_push_tokens`, and `turn_credential_cache`, and the required call RPCs; the client and local SQL are ahead of production. | Local call implementation and migrations are present. Prepared dependency-aware deployment inventory; no SQL was applied. | Read-only production SQL: all three tables absent, call RPC-name query empty; ledger latest `20261130054900`. | Voice/video calls cannot complete against this production project. |
| VY-CALL-02 | P1 | The production Edge Function list lacks `call-turn-credentials` and `send-incoming-call-notification`. | Both function sources exist locally; deployment awaits credentials and migration preflight. | Dashboard showed 5 deployed functions; neither call function is listed. | No live TURN credential or incoming-call function path. |
| VY-DB-01 | P1 | Two local migrations share version `202612030001`; normal migration planning is unsafe until reconciled. | Read both files and checked production ledger. Their effects are present in the live schema, but the shared version is not recorded. Conflict remains unresolved; historical source was not rewritten. | Read-only query: duplicate version absent; `get_chat_partner_profiles_v1(uuid[])` exists and `source_answers_hash` default is `''::text`. | No safe `db push`/migration dry-run was available. |
| VY-ADMIN-01 | P1 | Admin Panel source and deployment configuration are absent from this workspace. | Located production admin tables/RPCs and recorded the external-repository dependency. | No web project manifest or admin UI module found. | Admin workflows and production dashboard URL cannot be built or verified here. |
| VY-ADMIN-02 | P1 | Production admin base tables and dashboard/member-directory RPCs are not represented by local migrations, preventing reproducible admin deployments. | Read-only inventory recorded existing tables, RLS, RPC names and grants. | Some feature-flag/premium operations exist locally; base table and dashboard/member-directory DDL was not found. | Database drift and auditability remain unresolved. |
| VY-FONT-01 | P2 | `test/app_typography_test.dart` referenced nonexistent `ThemeData.fontFamily` getters. | Corrected the test to assert the font family/fallback on `textTheme.bodyLarge`. | `dart format`: exit 0; `flutter pub get`: exit 0; corrected typography suite: PASS, exit 0 (3 tests). | Visual font rendering on physical devices remains unverified. |
| VY-VERIFY-01 | P2 | The full Flutter analyzer is unusually slow on this host. | Ran six focused suites after dependency resolution. | Typography 3, calling/FCM 9, security/storage 5, call-duration 2, adult-eligibility 3, Discover widget 7: 29 tests PASS, all exit 0. `flutter analyze --no-pub` produced no diagnostics and was interrupted at 5 minutes; NOT VERIFIED, exit 1 due interruption. | Other features and static-analysis findings may remain undetected. |
| VY-SEC-01 | P2 | `.env` contains secret-setting names; this workspace has no Git metadata to inspect committed history. | Values were not printed; `.gitignore` excludes `.env`, `.env.*`, and keystores. Flutter source contains public client keys, not a service-role key. | Name-only environment inspection and source search. | Cannot prove whether credentials were ever shared or committed elsewhere. |
| VY-UI-01 | P2 | Visual checks on physical Android sizes/themes and two-device calling were not performed. | Source inventory and existing responsive test intent reviewed. | No physical-device session or completed widget test in this pass. | Runtime clipping, audio routing, and network handoff remain unverified. |

## Deployment decision

Production deployment remains **BLOCKED**. The Dashboard is usable for read-only SQL checks, but CLI migration listing/dry-run did not complete, the local access token previously returned HTTP 401, `supabase/config.toml` is absent, the duplicate migration version is unresolved, and required Metered/TURN/FCM secrets are missing. No schema, Edge Function, hosting, or app release changes were made.

## Verification summary

- **PASS:** `flutter pub get` exit 0; `dart format test/app_typography_test.dart` exit 0; six focused suites totaling 29 tests passed (typography, calling/FCM, security/storage, call duration, adult eligibility, Discover widget). Read-only production queries completed for migration ledger, call objects, admin table RLS, and selected RPC metadata.
- **Fixed local test defect:** Initial typography test compilation failed because of invalid `ThemeData` getters; the assertions now inspect the text style and pass.
- **NOT VERIFIED:** `flutter analyze --no-pub` (interrupted at 5 minutes with no diagnostics), remaining feature/widget suites, SQL migration tests, Edge Function runtime tests, Admin Panel tests, signed bundle/AAB refresh, two-device QA, and live voice/video smoke tests.

See [VYOM_FEATURE_FUNCTIONALITY_MATRIX.md](./VYOM_FEATURE_FUNCTIONALITY_MATRIX.md), [VYOM_DATABASE_RLS_SECURITY_AUDIT.md](./VYOM_DATABASE_RLS_SECURITY_AUDIT.md), [VYOM_ADMIN_PANEL_INTEGRATION_REPORT.md](./VYOM_ADMIN_PANEL_INTEGRATION_REPORT.md), and [VYOM_PRODUCTION_DEPLOYMENT_REPORT.md](./VYOM_PRODUCTION_DEPLOYMENT_REPORT.md) for details.

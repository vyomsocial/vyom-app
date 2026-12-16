# VYOM Admin Panel Integration Report

**Date:** 2026-12-09  
**Result:** **BLOCKED — Admin Panel source is not present in the supplied workspace.**

## Repository discovery

The workspace contains the Flutter app, `supabase/`, reports, assets, and design/reference folders. A bounded search found no `package.json`, admin/dashboard app directory, admin Flutter feature module, or hosting config. The workspace root is not a Git checkout. Therefore there is no Admin Panel build, test suite, route, deployment provider, or production URL to inspect or change.

## Production backend evidence

Read-only Supabase checks found:

- Tables: `admin_users`, `admin_role_assignments`, `admin_audit_logs`, `user_reports`.
- RLS is enabled on all four sampled tables. No policies were listed for the three admin tables; `user_reports` has reporter INSERT and reporter SELECT policies.
- Admin RPCs include dashboard overview, member directory/detail, role assignment/MFA listing, permission checks, and feature-flag operations.
- Sampled sensitive admin RPCs deny `anon` and `authenticated` execution and allow `service_role`. `admin_manage_community_member_v1` is an authenticated exception for circle-level membership management; its local migration checks circle roles.
- Some feature-flag/premium operations are represented in local migrations, but the base admin tables and production dashboard/member-directory RPC definitions were not found in the local migration set. This is a schema-source drift concern, not proof that production lacks controls.

## Findings

| ID | Severity | Finding / root cause | Fix/action | Tests/deployment | Remaining risk |
|---|---|---|---|---|---|
| VY-ADMIN-01 | P1 | Admin Panel repository/source/hosting configuration is missing. | Recorded the exact missing dependency; no replacement panel was invented. | No build, login, role, or browser tests can run. | Admin UI integration cannot be delivered from this checkout. |
| VY-ADMIN-02 | P1 | Production admin data model/RPCs lack corresponding local migration source. | Captured read-only schema/grant evidence. | No database changes or admin operation tests. | Reproducible deployment and independent authorization audit remain incomplete. |
| VY-ADMIN-03 | P1 | Admin statistics, moderation workflows, remote configuration, audit displays, and privileged actions cannot be traced through UI → API → DB without the panel. | Requires the panel repository and its deployment provider/config. | NOT VERIFIED. | No claim of a functional centralized Admin Panel is made. |

## Needed to continue

Provide/access the existing Admin Panel repository and its authorized hosting configuration. The production panel must use a server-side privileged endpoint; service-role credentials must never be bundled in browser code. Then verify login/roles, member search, report moderation, audit log, dashboard metrics, remote config, negative authorization tests, production URL, and post-deploy smoke checks.

## Source audit update — 2026-12-10

A fresh workspace scan still finds no centralized Admin Panel source, `package.json`, hosting configuration, or admin deployment target. The Flutter app does contain a Circle-level admin sheet for membership, requests, and Circle settings; that mobile feature does not supply the missing centralized member/report moderation panel. Existing production schema observations remain historical read-only evidence and do not replace a current panel or server authorization review. No admin code or production configuration was changed.

## Live VPS baseline and implementation plan

This section supersedes the earlier source-discovery status: the current session obtained the deployed VYOM Admin Panel source and confirmed the live service on the VPS. The earlier conclusion was accurate for the files originally supplied to the workspace, but the live deployment is now available for inspection.

### Verified live baseline

- `https://admin.vyomsocial.com/` is served from the isolated VYOM Nginx virtual host. HTTPS, HTTP-to-HTTPS redirection, `/healthz`, and the admin API health endpoint were verified.
- The VYOM API runs as `vyom-admin-api.service` on `127.0.0.1:8137`. A host-specific CSP issue that blocked the dashboard assets was corrected and the page reloaded without new browser-console errors.
- The VYOM vhost and service are isolated from Vertex. Vertex's `ott.barg.in` remained available; no Vertex backend, container, or route was changed.
- The deployed UI and API currently provide overview, BARG data, member directory/detail, safety reports, audit log, roles/access control, and R2 object metadata. Suspension, verification-flag, report-status, and role changes are exposed as reason-bearing API actions.
- The UI explicitly marks several analytics and feature areas unavailable rather than fabricating numbers. These include personalization, personality, verification queue/provider, discovery, private-chat operations, community moderation, calls, and experiences.
- Local migration source contains `app_remote_config` plus `admin_list_feature_flags()` and `admin_set_feature_flag()`. The latter requires the `infrastructure.actions` permission, a reason, and writes an audit row. The deployed UI and API source inspected in this session contain no feature-flag route or UI action, so this database foundation is not yet a usable Admin Panel control. Production migration state must be verified before using it.

### App feature and data coverage to deliver

| App area | Data sources represented in local migrations/app | Current Admin Panel coverage | Planned outcome |
|---|---|---|---|
| Accounts and profiles | `profiles`, `user_profiles`, profile media/visibility, follows | Directory/detail, suspend and verified flag; some private fields intentionally suppressed | Add safe profile/account health summaries, status history, and scoped support actions |
| Discovery and connections | swipes, nearby discovery, friend requests, blocks, secret-crush matching | No dedicated operations view | Aggregate funnel/health metrics; resolve account-level abuse through report/account workflows, not private matching content |
| Chat and calls | conversations, messages, media references/cleanup, calls and call-push metadata | No dedicated operations view | Operational counts, delivery/error/abuse metadata, retention and failure signals; never expose message bodies or media contents |
| Communities | communities, join requests, membership, posts, polls, messages, events | No dedicated community moderation feed; some member controls exist in app-level Circle admin | Scoped community/member/post moderation with reasoned, audited decisions; protect private group content unless specifically authorized |
| VIBE | reels, media assets, likes, comments | R2 object metadata only; no feed moderation or processing view | Safe feed/processing and reports views; media remains private and is not previewed in admin |
| AI and personalization | VYOM AI/program, personality, interest, lifestyle and preference data | Status-only placeholders; no production aggregates connected | Privacy-reviewed aggregate service health and usage metrics; no raw answers, inferred sensitive traits, or private histories |
| Trust and verification | user reports and verification submissions | Report queue; verification provider/queue marked unavailable | Trust queue and case outcomes; no raw selfie/video, biometric evidence, or unnecessary reporter identity |
| Experiences and planning | date planner, virtual date, travel/venue and experience data | No dedicated view | Operational status and aggregate usage only where a production event source exists |
| Billing and entitlements | local entitlement migration and related app flows | No billing backend/metrics identified by the current panel | Connect only after confirming the production billing source; never expose payment credentials |
| BARG | imported profiles, posts, comments, hashtags, venues and sync runs | Existing BARG view and sync history | Retain current coverage; show source freshness and sync errors with clear provenance |
| Remote configuration | `app_remote_config` feature flags | DB RPC source exists locally; no Admin API/UI route observed | First safe control to integrate after production schema verification; show current value, impact, last change and require an audited reason |
| Storage and infrastructure | media metadata, R2 inventory, service health | Health/status and R2 inventory metadata | Keep content private; add service/queue health only from trusted operational telemetry |

The local migration inventory is not proof of the current production schema. Every data source and event definition must be checked against production before an area is labelled live. Missing telemetry must remain explicitly unavailable until a source, privacy purpose, retention policy, and metric definition are agreed.

### Phased execution plan

1. **Reconcile source and production state.** Establish a tracked/canonical Admin Panel source; compare local migrations, production tables/RPCs, deployed API routes, and UI calls. Record each feature's source, owner, freshness, privacy class, and current availability.
2. **Establish change safety.** Confirm a restorable production backup and a separate staging Supabase project. Reconcile duplicate migration versions and the missing local source for production Admin base tables/RPCs. Do not apply production schema changes before this gate.
3. **Connect existing safe control foundations.** Verify `app_remote_config` and its RPCs in production, then add a server-only feature-flag API and role-aware UI. The service-role key must remain server-side; changes must require `infrastructure.actions`, a meaningful reason, and an audit record. Test both authorized and denied roles.
4. **Build the operations console.** Organize navigation around Overview, People, Trust & Safety, Community, Discovery, Chat/Calls operations, VIBE, Programs/AI, Experiences, Billing, BARG, Infrastructure, and Access/Audit. Show each area as live, partial, or unavailable, with source and freshness. Add graphical metrics only when backed by a verified event source.
5. **Add feature-specific controls incrementally.** For each control, define its permission, scope, input validation, reason, audit event, idempotency/rate limit, rollback behavior, and negative-authorization tests before enabling it.
6. **Verify and deploy VYOM only.** Exercise each role in staging, test UI/API/database behavior and keyboard/mobile accessibility, deploy to the isolated VYOM vhost, run smoke checks, and confirm Vertex remains unchanged.

### Non-negotiable access and privacy rules

- Enforce authorization in the API/database, not only by hiding UI controls. Use least-privilege scopes for Super Admin, Trust & Safety, Support, Infrastructure, and read-only Audit roles.
- Every state-changing action must include an authenticated actor, permission check, validated reason, request identifier, audit record, and safe failure behavior. Role assignment remains through the existing authenticated Super Admin workflow.
- Do not display passwords, access/refresh tokens, service-role credentials, private message bodies, private media, raw biometric/verification evidence, raw personality answers, or sensitive inference histories.
- Admin analytics should favor aggregates and operational metadata. Member-level access should be purpose-limited and audited; absence of a trustworthy metric must be shown as unavailable, not zero.
- Do not provision the requested admin account by direct database writes or bypass the audited role workflow. Account setup still requires an authenticated existing Super Admin.

### Current blockers and completion criteria

- No authenticated existing Super Admin session is available for role assignment or end-to-end privileged UI verification. The supplied account remains unprovisioned; previous attempts were rolled back.
- Staging and backup/restore evidence are not confirmed. Production Admin base schema/RPC source is incomplete locally, and migration history contains a duplicate version prefix.
- Completion means every VYOM app area has a truthful coverage state and documented source; every enabled control passes role-positive and role-negative tests and produces an audit event; dashboard metrics match their source definitions; browser/accessibility and deployment checks pass; and Vertex is unchanged.

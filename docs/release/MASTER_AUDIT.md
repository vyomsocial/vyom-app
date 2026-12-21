# VYOM master audit

## Scope and baseline

This is a repository/source audit, not a production or device certification.
The existing worktree was dirty before this pass and contains staged,
unstaged, and untracked changes across Flutter, SQL, and Admin Panel files.
Those changes were preserved; no reset, clean, branch switch, commit, push,
merge, production migration, or deployment was performed during this pass.

The local branch at the prior baseline was
`fix/notification-and-support-routing`, HEAD
`392d9f232821f3d689d80dbe709bf49b63b520ed`; it was two commits ahead and zero
behind `origin/main` at that baseline. PRs #1–#4 were open and targeted `main`.
The observed heads were #1 `392d9f232821f3d689d80dbe709bf49b63b520ed`, #2
`500aaa5cb09f399da136fdbf57d92b31b7e844ec`, #3
`46558361592e06be5d028c531b5228e69cf96532`, and #4
`a5a487471a14bee7dad32ac2ecf85d63dd089023`. GitHub reported no check runs at
that time. No PR was merged.

## Findings and implementation status

| File / area | Problem and root cause | Severity | Proposed fix / dependency | Test required | Actual implementation status |
|---|---|---|---|---|---|
| `supabase/functions/guardian-consent/index.ts`; `supabase/migrations/20261218135600_guardian_consent_complete_verification.sql` | Prior consent flow performed separate challenge, profile, and audit REST writes; later writes could fail after challenge status changed. Revoke/resend updates could affect multiple rows but used singular response handling. | P0 / high | Replace with service-role-only transaction RPCs; lock profile before challenge; require current email, latest pending token, expiry, one-use status; audit in same transaction. | pgTAP rollback, multi-row, replay, and concurrent redemption tests; Edge error tests. | Implemented locally in the PR #4 migration/function. pgTAP source test added; not executed because PostgreSQL/Supabase CLI is unavailable. Actual concurrent two-session test remains blocked. |
| Flutter signup and `AdultOnlyRouteGate` | Pending teen consent previously made `verifyAgeEligibility` throw before onboarding could complete, leaving no accessible consent screen. | P0 / high availability | Permit profile creation in pending state while gating every authenticated feature route; query authoritative consent status; update on profile changes. | Pending/verified/declined/revoked route tests and restart/device tests. | Implemented locally: DOB validation no longer treats pending as permission; pending/declined/revoked show the consent status UI; verified status refresh is supported. Focused Flutter tests were stopped after over 10 minutes without output; no exit code. |
| `lib/core/services/guardian_consent_service.dart`; `lib/core/widgets/guardian_consent_screen.dart` | No Flutter request/status/resend/email-change flow existed. | P0 | Read the authenticated status RPC; call the Edge Function; distinguish provider acceptance from actual email delivery. | Flutter unit/widget tests for all states and failed/duplicate requests. | Service and screen added locally. Snapshot parsing tests added; backend integration cannot be run without deployed migration/function and configured Resend secrets. |
| `admin_panel/src/app/guardian-consent/verify/page.tsx` | Confirmation page needed explicit approval/decline and revocation actions without auto-approval or client-selected user IDs. | P0 | Token-only actions; disable duplicate clicks; no-referrer API fetch; explicit approve/decline and guardian revocation token. | Mobile/browser page tests for valid, expired, used, revoked, network-error paths. | Updated locally. Admin production build was stopped after over 10 minutes without completion; no exit code. |
| `supabase/functions/guardian-consent/guardian_consent_helpers.mjs` | Token generation/config validation had no dedicated regression tests. | P0 | Generate separate Web Crypto tokens; persist only SHA-256 hashes; validate HTTPS origin/sender; test provider acceptance semantics. | Node unit tests. | Added; helper tests passed in this session (exit code 0). Required secrets are not configured/verified here: `RESEND_API_KEY`, `GUARDIAN_CONSENT_FROM_EMAIL`, `GUARDIAN_CONSENT_APP_URL`. |
| `supabase/migrations/20261217153056` through `20261217175051` | Production migration mirrors and ledger were previously compared; no deployment is authorized. | P0 | Keep SQL mirrors exact; do not duplicate or apply production versions. | SQL syntax/ledger and RLS tests. | Six exact production versions were previously recorded and mirrored in PR #2. Duplicate-version check previously returned no duplicates. No migration was deployed. Live ledger was not queried again in this pass. |
| `lib/core/services/storage_media_service.dart`; `supabase/functions/r2-media/index.ts` | All media paths and deployed R2/CDN configuration cannot be established from source alone. | P0 | Keep all new uploads on `r2-media`; verify private bucket, exact CORS origins, CDN and object policy in approved backend environment. | R2 integration tests and Android/web upload/playback/delete tests. | Flutter source paths route new user uploads through R2. `R2_MEDIA_ALLOWED_ORIGINS` and R2 secret values were not inspected. Provided bucket `vyom` and CDN `https://cdn.mygopal.in` are not live-verified; CDN is not referenced by the current service. Matrix: [R2_MEDIA_AUDIT.md](./R2_MEDIA_AUDIT.md). |
| `lib/features/experiences/services/advanced_experiences_service.dart` | Legacy voice-intro Supabase Storage read/delete compatibility remains. | P1 | Keep legacy reads/deletes for existing objects; never use Supabase Storage for new uploads; migrate only under a separately approved plan. | Legacy and R2 voice-intro integration tests. | New voice introductions use R2; legacy removal paths remain. No objects were migrated/deleted. |
| `lib/features/call`; `supabase/functions/call-turn-credentials`; FCM | No two-device, real-network call or terminated-app notification evidence is available. | P0 | Verify TURN/FCM configuration and test call state, authorization, cleanup, and notification deep links on two devices. | Two-device voice/video test and foreground/background/terminated FCM tests. | Not verified. `TURN_ROTATOR_SECRET` and Metered/FCM configuration values were not read. Physical-device testing remains required. |
| `lib/core/services/billing_service.dart`; `supabase/functions/verify-play-purchase`; `supabase/functions/google-play-rtdn` | Production verification depends on Play Console products, service-account access, deployed additive schema/functions, and a real Play test cycle. | P1 | Keep production rollout gated on deploying the migration/functions, configuring Play and RTDN, wiring credit consumption into its feature flows, and testing renewals/refunds on an internal track. | Flutter/Deno/pgTAP checks plus real Play internal-test purchase, restore, cancellation, expiry, refund/revoke tests. | Billing code now queries Play products and prices, verifies purchases server-side, tracks status/expiry and hashed-token idempotency, and separates Premium from identity verification. Tests and live deployment were not verified in this environment. Setup: [GOOGLE_PLAY_BILLING_SETUP.md](../GOOGLE_PLAY_BILLING_SETUP.md). |
| Admin Panel support mutations and `supabase/migrations/20261218135500_support_admin_mutations_atomic.sql` | Earlier mutations could report false success or partially update notes/status. | P1 | Use transactional RPCs and validate HTTP/body responses; preserve private internal notes and server-side authorization. | Failed/successful/duplicate/unauthorized support mutation tests. | Existing Admin mutation unit tests passed 5/5 (exit code 0). Production build result remains pending at time of drafting. Live server authorization and end-to-end ticket flow were not tested. |
| `supabase/functions/delete-account`; Flutter deletion service | Account deletion depends on R2 and legacy cleanup configuration; no live deletion test is available. | P1 | Keep deletion success tied to confirmed backend success; retain Auth state on cleanup failure. | Edge tests and live staging account lifecycle test. | Combined Edge tests passed, including scoped cleanup and retry-preservation cases. No production data was deleted. Detail: [ACCOUNT_DELETION_AUDIT.md](./ACCOUNT_DELETION_AUDIT.md). |
| `.github/workflows/ci.yml` | CI has not yet run on GitHub, so local source changes have no hosted check evidence. | P1 | Run PR-only formatting, analyzer, Flutter tests, Admin tests/build, Edge tests, and duplicate migration version checks. | Successful GitHub Actions run on the current PR head. | Workflow added locally; no hosted CI run was observed in this pass. |

## Open pull request recommendation

| PR | Recommendation | Evidence / dependency |
|---|---|---|
| #1 notifications | Needs checks before merge | Head recorded above; zero check runs observed. The notification fallback-routing fix belongs only in #1. |
| #2 production migration mirrors | Blocked pending independent ledger recheck and checks | Six versions were previously SQL-compared; no deploy occurred. Do not mix notification changes into this PR. |
| #3 Admin Panel | Needs checks before merge | Atomic support RPC and response validation are present; 5/5 mutation tests passed. Live authorization and build/check results must be confirmed. |
| #4 guardian consent | Needs changes / backend deployment and testing required | This pass adds transactional SQL and Flutter integration locally, but no migration/function was deployed and no database/device integration test ran. |

The PRs do not depend on one another for code compilation based on the recorded
diffs. PR #4 must land with its schema/RPC migration; it must not be merged as
an Edge Function-only change. Recommended order after fresh checks: #1, #3, #2
only after a live ledger recheck, then #4 only after backend migration/function
deployment and integration tests are separately approved.

## Current validation limitations

- Node Edge/helper suite: exit code 0, 11/11 tests.
- Admin mutation suite: exit code 0, 5/5 tests.
- Admin production build: stopped after over 10 minutes without completion; no exit code.
- Focused Flutter tests: stopped after over 10 minutes without completion; no exit code.
- `flutter analyze --no-pub`: stopped after 120 seconds without output; no exit code.
- Dart formatter: completed for touched Dart files with exit code 0; a multi-file
  formatter invocation was stopped after more than seven minutes with no output,
  then smaller formatter invocations completed successfully.
- `flutter analyze`, full Flutter suite, SQL/pgTAP, APK/AAB, signature checks,
  live R2, and two-device call tests have not been verified in this pass.

The final release gate is **NOT READY FOR RELEASE** until the remaining P0
backend configuration, SQL integration, R2 live configuration, and physical
device blockers are resolved.

# VYOM Security and RLS Verification

**Updated:** 2026-12-09 15:21 UTC  
**Result:** Local regression tests passed; production security verification remains partial.

## Local verification

- The serial Flutter suite passed **171/171** tests (exit 0), including security/storage, chat authorization behavior, call token ownership, media validation, and migration contract tests present in the repository.
- Edge Function Node unit tests passed **6/6** (exit 0), covering CORS allowlisting, bounded JSON parsing, XML escaping, and account-deletion failure behavior.
- `flutter analyze --no-pub` passed once before the final logo constraint edit, but the repeated post-edit run was interrupted without diagnostics. Final analyzer status: **NOT VERIFIED**.
- Deno type checking and function runtime tests were **NOT RUN** because Deno is not installed.

## Production evidence and limits

The last successful read-only Dashboard inspection recorded in existing audit reports sampled admin-related tables and policies, and found that the call schema and call functions were absent. That evidence is not a complete production RLS test. No staging database, `pgTAP`, `SET ROLE`/impersonation matrix, Storage policy test, or authenticated/unauthenticated production endpoint test was run during this pass.

The local migration set has a duplicate version prefix (`202612030001`). The production ledger inspected earlier did not contain that version. Migration repair or deployment was intentionally not performed without staging history reconciliation.

## Age and safety controls

The app contains a local adult eligibility gate and associated migration source, and Flutter unit/widget tests cover parts of that behavior. This does not establish robust age assurance, production enforcement across every API/table, or operational child-safety workflows. Production deployment, moderation/support operation, account appeal handling, and jurisdiction-specific compliance remain outside verified evidence.

## Required security sign-off

- Reconcile and stage all pending migrations, then run the repository’s SQL assertions against the target schema and roles.
- Verify deny-by-default behavior for `anon`, unrelated authenticated users, blocked users, non-members, and service-only admin RPCs.
- Verify Storage ownership, privacy, deletion behavior, and rate limits with real staging objects.
- Check deployment secrets by name and configuration state without printing values; validate TURN rotation and FCM delivery.
- Retest production endpoints after deployment and preserve query/output evidence without personal data.

**Conclusion:** Passing local tests are useful regression evidence, but production RLS and policy isolation remain **NOT VERIFIED**.

## App security audit update — 2026-12-10

The current app source now confirms that user reports are inserted into `user_reports`, optional blocking is a separate operation, account deletion invokes the authenticated `delete-account` function, privacy controls call persistence APIs, and the adult route gate is backed by local database-enforcement migration source. These are source-wiring findings only; the production policies and services remain unverified.

### New Circle geo-scope finding — P1

`apply_to_community_v1` is a `SECURITY DEFINER` RPC granted to authenticated users and compares a country Circle against the caller-provided `p_user_country`. For nearby Circles it computes distance from caller-provided `p_user_lat` and `p_user_lon`. A caller can bypass these UI checks by invoking the RPC with fabricated values, receive membership, and then satisfy membership-based Circle post access. The app now reads the current profile country, fails closed when it is missing, blocks country-scoped join actions when ineligible, and has an 8-test focused suite. Those client-side changes improve ordinary UI behavior but do not close the authorization flaw.

Do not describe geo scope as an access-control boundary until the server derives country from trusted server-side state and nearby eligibility uses a trusted verification source or the product disables that restriction. A local database migration was not added or deployed without an available staging database, reconciled migration history, and SQL test environment. This issue remains release-blocking.

### Fresh local evidence

- Full `flutter analyze --no-pub`: PASS, no issues, after the Circle lifecycle guard fix.
- `flutter test --no-pub --concurrency=1 test\\community_post_feed_filter_test.dart`: PASS, 8/8, including unknown-country fail-closed and matching/nonmatching country checks.
- Full Flutter suite previously passed 171/171 before the two new Circle eligibility tests; it has not yet been rerun with those tests included.
- Production RLS, geo RPC authorization, storage isolation, pgTAP, Deno checks, and two-account/device flows: NOT VERIFIED or NOT RUN.

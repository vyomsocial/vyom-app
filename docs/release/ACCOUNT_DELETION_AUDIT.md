# Account deletion audit

## Current flow

Flutter calls the authenticated `delete-account` Edge Function through
`DatabaseService.deleteCurrentUserAccount`. The client checks HTTP status and
the `{ success: true }` response before signing out. Failures are logged and
return `false`; the client does not report deletion success.

The Edge Function validates the bearer token with Supabase Auth, resolves the
user ID server-side, and delegates to `deleteAccountData`. Cleanup is scoped to
that user. It cleans up conversation/media references, legacy Supabase Storage
objects, R2 objects via `r2-media`, and call push tokens before deleting the
Auth user. If cleanup or Auth deletion fails, it returns an error and does not
claim success.

## Evidence

- `supabase/functions/delete-account/index.ts` authenticates the user and
  supplies only the authenticated user ID to cleanup.
- R2 deletion is called with the service credential from the Edge Function
  environment; the value is not returned to Flutter.
- `supabase/functions/delete-account/account_deletion.test.mjs` verifies
  scoped cleanup ordering and that cleanup failures preserve Auth/push-token
  state for retry.
- The Edge Node test command run in this session passed 7 account-deletion and
  shared-security tests as part of 11 combined tests (exit code 0).

## Remaining gaps

- No live Supabase account-deletion integration test was run.
- No production R2/legacy Storage inventory was available.
- The Admin Panel retention behavior for tickets, reports, audit rows, and
  legal retention was not verified against production policy.
- No physical-device deletion and post-deletion login test was performed.

No production data or media was deleted during this audit.

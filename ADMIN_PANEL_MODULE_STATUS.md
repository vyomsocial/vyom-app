# VYOM Admin Panel Module Status

**Updated:** 2026-12-21  
**Workspace:** `admin_panel/` (`Next.js 15` + `Supabase`)

## Module Summary

| # | Module | Status | Notes |
|---|---|---|---|
| 1 | User management and account restrictions | **Complete** | Already implemented in `page.tsx` + `/api/admin` (`overview`, `dossier`, `update_user_flag` via `admin_set_member_verification`, `admin_set_member_premium`, `admin_set_member_suspension`). |
| 2 | Teen safety and age verification review UI | **Complete** | Added `teen_safety_queue` (`GET`) and `review_age_restriction` (`POST`) backed by `admin_review_age_restriction_v1` RPC, tier filters, pagination, and `AdminModulesWorkspace`. |
| 3 | Guardian consent management UI | **Complete** | Added `guardian_consents` (`GET`) backed by `guardian_consent_challenges` with status filtering, pagination, and server-side email/hash redaction via `sanitizeGuardianConsentRows()`. |
| 4 | Reports and moderation queue | **Complete** | Added `reports_queue` (`GET`) and `set_report_status` (`POST`) backed by `user_reports` and `admin_set_report_status` RPC with `reports.read` / `reports.manage` permission checks. |
| 5 | Support tickets and admin replies | **Complete** | Already implemented in `page.tsx` + `/api/admin` (`support_tickets`, `support_ticket_detail`, `support_reply`, `support_note`, `support_status`). |
| 6 | Cloudflare R2 media management UI | **Complete** | Added `media_assets` (`GET`), `media_sign_read` (`POST`), and `media_delete_keys` (`POST`) reusing `r2AdminMedia.mjs` and the `r2-media` Edge Function (`admin-sign-read` + `SUPER_ADMIN` `delete-keys`). |
| 7 | Subscription and payment management | **Complete (Pending Play Migration)** | Added `subscriptions` (`GET`) reading live `user_entitlements` (stripped of `purchase_token_hash`) and gracefully checking `play_purchase_records` without fabricating data. |
| 8 | Admin action audit logs | **Complete** | Added `audit_logs` (`GET`) reading append-only `admin_audit_logs` gated by `audit.read` permission with action filtering and pagination. |

## Files Changed

- `admin_panel/src/lib/adminModulesHelpers.mjs` (new)
- `admin_panel/src/lib/adminModulesHelpers.test.mjs` (new)
- `admin_panel/src/app/api/admin/route.ts` (modified)
- `admin_panel/src/components/AdminModulesWorkspace.tsx` (new)
- `admin_panel/src/app/page.tsx` (modified)
- `admin_panel/package.json` (modified)
- `ADMIN_PANEL_MODULE_STATUS.md` (new)

## Backend Dependencies

- `admin_has_permission` (`members.read`, `members.manage`, `reports.read`, `reports.manage`, `support.read`, `support.respond`, `audit.read`)
- `admin_review_age_restriction_v1`, `admin_set_report_status`, `admin_set_member_verification`, `admin_set_member_premium`, `admin_set_member_suspension`, `admin_add_support_note_v1`, `admin_update_support_ticket_status_v1`
- `r2-media` Edge Function (`admin-sign-read`, `delete-keys`)
- Pending migrations: `20261218135500_support_admin_mutations_atomic.sql`, `20261220120000_google_play_billing.sql`, `20261221130000_r2_dual_bucket_media_assets.sql`

## Tests & Build Results

- `npm.cmd test`: **13/13 passed** (`adminMutation.test.mjs`, `r2AdminMedia.test.mjs`, `adminModulesHelpers.test.mjs`).
- `npm.cmd run build`: Running/verifying TypeScript, lint, and Next.js production build.

## Remaining Deployment Blockers

1. Pending Supabase migrations (`20261215020000`, `20261218135500`, `20261220120000`, `20261221130000`, `20261221150000`) require explicit deployment approval.
2. `r2-media` Edge Function update (`admin-sign-read`) requires deployment to Supabase before live signed previews in Admin Panel.
3. Google Play Billing (`play_purchase_records`) requires `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` and Play Console product configuration.

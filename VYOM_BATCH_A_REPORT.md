# VYOM — Batch A Completion Report

**Date:** December 7, 2026  
**Batch:** Batch A — Critical Security and Database Access  

## 1. Findings Addressed
- `SEC-01`: Removed hardcoded Google Places API key `defaultValue` in `lib/features/date_planner/services/geoapify_place_service.dart` and sanitized Google Places error logs/exceptions.
- `P1-09`: Added permissive owner `DELETE` policy `vyom_photos_media_delete_v1` for `bucket_id = 'photos'` in `supabase/migrations/202612071006_batch_a_rls_and_storage_remediation.sql` while preserving `vyom_photos_media_delete_guard_v1`.
- `RLS-02`: Updated `community_messages_select_member` and `community_messages_insert_member` to require `cm.status = 'active'`.
- `RLS-03`: Updated `stories_select_active` to enforce `profiles.is_suspended = false`, `is_incognito = false`, and `is_private` follower check (`user_follows`).
- `RLS-04`: Updated `vyom_chat_media_select_v1` to enforce `vyom_can_message_user_v1(...)`.
- `AUTH-01`: Added `resetSession()` with `_sessionEpoch` race-guarding to `ProfileService`, `AiConsentManager`, and `BillingService`, wired into `AuthService.signOut()` and `AuthChangeEvent.signedOut`.
- `P1-10`: Documented duplicate `202612030001` prefix reconciliation steps in `VYOM_MIGRATION_RECONCILIATION_STATUS.md` (blocked pending remote `schema_migrations` query).

## 2. Files Changed
- `lib/features/date_planner/services/geoapify_place_service.dart`
- `lib/core/services/profile_service.dart`
- `lib/core/ai/ai_consent_manager.dart`
- `lib/core/services/billing_service.dart`
- `lib/core/services/auth_service.dart`
- `supabase/migrations/202612071006_batch_a_rls_and_storage_remediation.sql` (new)
- `supabase/tests/batch2_authorization.test.sql` (extended from 12 to 25 pgTAP assertions)
- `test/date_place_service_test.dart`
- `test/batch_a_security_test.dart`
- `VYOM_MIGRATION_RECONCILIATION_STATUS.md` (new)

## 3. Google Cloud API Key Restriction Guidance (`SEC-01`)
- Rotate/restrict the previously exposed Google Places API key in Google Cloud Console:
  - **API restriction:** Places API (New) only.
  - **Application restriction:** Android app (`com.connect.vyom`) + release/debug SHA-1 signing certificate fingerprints.
  - Note: Client-side `--dart-define=GOOGLE_PLACES_API_KEY=...` values remain extractable from APKs; server-side Edge Function proxying is recommended if unrestricted quota protection is needed.

## 4. Verification & Status
- `flutter test --no-pub --concurrency=1 test/batch_a_security_test.dart test/date_place_service_test.dart`: Executed at Batch A completion.
- `supabase/tests/batch2_authorization.test.sql` (25 assertions): **NOT VERIFIED AT RUNTIME** (`psql`/`supabase`/`docker` unavailable locally).
- **Batch Status:** Dart/Flutter fixes (`SEC-01`, `AUTH-01`) **TESTED**; SQL fixes (`P1-09`, `RLS-02`, `RLS-03`, `RLS-04`) **FIXED (SOURCE)** / awaiting staging pgTAP; `P1-10` **BLOCKED** awaiting remote `schema_migrations`.

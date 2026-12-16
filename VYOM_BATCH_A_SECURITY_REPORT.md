# VYOM — Batch A Security Remediation Report

Date: 2026-12-07  
Scope: `P1-02`, `P2-07`, `P1-09`, `P2-01`–`P2-06`, `P2-08`, `P2-09`, `P2-14`–`P2-16`

## Summary of Changes

| Finding | Status | Implementation |
| --- | --- | --- |
| `P1-02` | Fixed in source (unit tested) | Added [secure_local_storage.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/secure_local_storage.dart) implementing `LocalStorage` over `FlutterSecureStorage` with safe one-time migration from `SharedPreferences` (legacy key removed only after secure write verification). Wired into `AuthService.initialize()` in [auth_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/auth_service.dart). |
| `P2-07` | Fixed in source (unit tested) | Set `android:allowBackup="false"` in [AndroidManifest.xml](file:///c:/Users/Administrator/Desktop/Vyom/android/app/src/main/AndroidManifest.xml). |
| `P2-08` | Fixed in source | Added `_clearUserScopedPreferences()` in `AuthService.signOut()` ([auth_service.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/services/auth_service.dart)) to clear user-scoped `SharedPreferences` entries on logout while preserving device theme keys. |
| `P2-09` | Fixed in source | Normalized `AuthException` and unexpected errors in [email_auth_bottom_sheet.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/auth/widgets/email_auth_bottom_sheet.dart) to prevent account enumeration and raw exception leakage. |
| `P1-09` | Fixed in SQL migration (`NOT DEPLOYED`) | Recreated `vyom_photos_media_delete_guard_v1` in [202612071001_batch_a_storage_rls_and_security.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071001_batch_a_storage_rls_and_security.sql) so authenticated owners can delete their own private profile photos. |
| `P2-01` | Fixed in SQL migration (`NOT DEPLOYED`) | Set `security_invoker = true` on `public.discoverable_profiles_v2` in [202612071001_batch_a_storage_rls_and_security.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071001_batch_a_storage_rls_and_security.sql). |
| `P2-02` | Fixed in SQL migration (`NOT DEPLOYED`) | Added `is_current_member_active()` and `explore_user_controls` (`block`) checks to `public.delete_conversation_messages_v1`. |
| `P2-03` | Fixed in SQL migration (`NOT DEPLOYED`) | Tightened `calls_read_participant` RLS policy to active members without mutual blocks. |
| `P2-04` | Fixed in SQL migration (`NOT DEPLOYED`) | Set `file_size_limit = 52428800` (50 MiB) on `storage.buckets` for `verification-docs`. |
| `P2-05` | Fixed in SQL migration (`NOT DEPLOYED`) | Restricted `vyom_photos_public_read_v1` on `storage.objects` from `public` to `authenticated`. |
| `P2-06` | Fixed in SQL migration (`NOT DEPLOYED`) | Added `ON DELETE CASCADE` FK from `vyom_private_profile_media_objects.owner_id` to `auth.users(id)` and a `storage.objects` `AFTER DELETE` cleanup trigger. |
| `P2-14`–`P2-16` | Fixed in Edge Function source (`NOT DEPLOYED`) | Replaced wildcard `*` CORS origin with `ALLOWED_ORIGIN` env configuration in [ai-wingman/index.ts](file:///c:/Users/Administrator/Desktop/Vyom/supabase/functions/ai-wingman/index.ts), [send-incoming-call-notification/index.ts](file:///c:/Users/Administrator/Desktop/Vyom/supabase/functions/send-incoming-call-notification/index.ts), and [delete-account/index.ts](file:///c:/Users/Administrator/Desktop/Vyom/supabase/functions/delete-account/index.ts); added malformed JSON handling and `<user_context>`/`<user_prompt>` delimiter isolation in `ai-wingman`. |

## Verification

- `dart format`: 4 files formatted cleanly.
- `dart analyze` on modified Batch A Dart files + [batch_a_security_test.dart](file:///c:/Users/Administrator/Desktop/Vyom/test/batch_a_security_test.dart): **No issues found**.
- `flutter test --no-pub test/batch_a_security_test.dart`: **4/4 passed**.
- SQL migration (`202612071001_batch_a_storage_rls_and_security.sql`) and Deno Edge Functions: **RUNTIME NOT VERIFIED** (no local `psql`/`supabase`/`docker`/`deno` installed; not pushed to remote).

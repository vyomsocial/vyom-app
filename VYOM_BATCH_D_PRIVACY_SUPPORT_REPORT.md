# VYOM — Batch D Privacy, Support, Travel & AI Consent Report

Date: 2026-12-07  
Scope: Privacy Center Read Receipts & 2FA, Help Center `support_tickets`, Cloud Travel Mode, `AiConsentManager` hydration, Scoped GDPR Export, Username Availability RPC

## Summary of Changes

| Feature | Status | Implementation |
| --- | --- | --- |
| Read Receipts Toggle | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `read_receipts boolean` to `public.profile_visibility` in [202612071004_batch_d_privacy_support_travel.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071004_batch_d_privacy_support_travel.sql) and replaced placeholder tile with persisted `SwitchListTile` in [privacy_center_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/privacy/screens/privacy_center_screen.dart). |
| Two-Factor Authentication (TOTP MFA) | Implemented in Flutter | Wired `Supabase.instance.client.auth.mfa` (`listFactors`, `enroll`, `challenge`, `verify`, `unenroll`) into [privacy_center_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/privacy/screens/privacy_center_screen.dart). |
| Scoped GDPR Export | Implemented in Flutter | Scoped `_exportPersonalData()` in [privacy_center_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/privacy/screens/privacy_center_screen.dart) to authenticated `user_id`, `exported_at`, and user-owned privacy/AI data. |
| Help Center Support Tickets | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `public.support_tickets` table with active-member owner RLS in [202612071004_batch_d_privacy_support_travel.sql](file:///c:/Users/Administrator/Desktop/Vyom/supabase/migrations/202612071004_batch_d_privacy_support_travel.sql) and wired submission in [help_center_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/help/screens/help_center_screen.dart). |
| Cloud-Synced Travel Mode | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `public.user_travel_preferences` table + owner RLS and updated [travel_mode_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/discover/screens/travel_mode_screen.dart) to hydrate from and upsert to Supabase alongside `SharedPreferences`. |
| `AiConsentManager` Hydration | Implemented in Flutter | Added `hydrateFromSupabase()` in [ai_consent_manager.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/core/ai/ai_consent_manager.dart) syncing `social_preferences`. |
| Real Username Check | Implemented in Flutter & SQL (`SQL NOT DEPLOYED`) | Added `public.check_username_available_v1(text)` RPC and replaced simulated delay check in [step01_account_setup_screen.dart](file:///c:/Users/Administrator/Desktop/Vyom/lib/features/onboarding/screens/step01_account_setup_screen.dart). |

## Verification

- `dart analyze`: **No issues found** on all Batch D Dart files.
- `flutter test --no-pub test/batch_d_privacy_support_test.dart`: **2/2 passed**.
- SQL migration `202612071004_batch_d_privacy_support_travel.sql`: **RUNTIME NOT VERIFIED** (not deployed to remote).

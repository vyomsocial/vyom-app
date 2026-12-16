# VYOM Feature Functionality Matrix

**Date:** 2026-12-09  
This is a source/backend inventory, not a claim that every flow passed end-to-end. A screen or service existing in source does not prove production functionality.

| Feature area | Local source found | Production/backend evidence | Result |
|---|---|---|---|
| Splash, login, registration, onboarding | `lib/features/auth/`, `lib/features/onboarding/`, `lib/main.dart` | Supabase auth config exists; no account journey was run. | NOT VERIFIED end-to-end |
| Profiles and profile editing | `lib/features/profile/`, `lib/models/`, repositories/services | `profiles` exists; no two-account edit/view test was run. | Source present; live flow NOT VERIFIED |
| Home/feed, Explore, Discover | `lib/features/explore/`, `lib/features/discover/` | Discover widget suite passes 7 tests; no authenticated live feed pass. | Widget PASS; production flow NOT VERIFIED |
| Matching and connections | `lib/features/connections/`, `lib/features/soulmatch/` | No production recommendation/match test in this pass. | NOT VERIFIED |
| Circles and communities | `lib/features/community/` | Production admin/community RPC exists; no membership workflow run. | NOT VERIFIED end-to-end |
| One-to-one chat and media | `lib/features/chat/`, media services | Production conversations exist; private media authorization, delivery, retries, and two-account behavior not tested live here. | NOT VERIFIED |
| Voice/video calling | `lib/features/call/`, WebRTC controller and signaling service | Production `calls`, `call_push_tokens`, `turn_credential_cache`, call RPCs, and both call Edge Functions are absent. | BLOCKED in production |
| Stories and Vibe | `lib/features/vibe/`, profile stories and repositories | No current production smoke test. | NOT VERIFIED |
| Date planner and experiences | `lib/features/date_planner/`, `lib/features/experiences/`, `lib/features/virtual_date/` | No live booking/event flow tested. | NOT VERIFIED |
| Notifications and FCM | `lib/features/notifications/`, `call_push_notification_service.dart` | Firebase source/config exists locally; live device token delivery not tested. | NOT VERIFIED |
| Settings, privacy, safety, reports | `lib/features/settings/`, `privacy/`, `safety/`, `trust/` | Production `user_reports` has RLS and reporter insert/read policies; moderation actions not exercised. | Partial backend evidence; NOT VERIFIED end-to-end |
| AI and external integrations | `lib/features/vyom_ai/`, local Edge Function source | External provider secrets/service health not verified. | NOT VERIFIED |
| Billing/subscriptions | `lib/features/subscriptions/`, billing service | Local billing migration/function source exists; Play purchase verification not exercised. | NOT VERIFIED |
| Admin Panel | No admin module or web project found | Production admin tables and RPCs exist, but UI source/hosting config is missing. | BLOCKED by missing repository |

## Calling source checks

Source inspection found the previously added call debounce, user-pair lock migration, FCM token reassignment/unregister handling, pending call notification navigation, ICE/stats timer disposal, Bluetooth routing helper, and foreground-service task cleanup. These are **source-presence checks only**. Production call infrastructure is absent, and no completed automated or physical-device call test verifies them live.

## Test results

- `flutter pub get`: PASS, exit 0.
- `dart format test/app_typography_test.dart`: PASS, exit 0.
- `flutter test --no-pub test/app_typography_test.dart`: PASS, exit 0 (3 tests), after correcting the invalid `ThemeData` getter assertions.
- `flutter test --no-pub test/batch_b_calling_fcm_test.dart`: PASS, exit 0 (9 tests).
- `flutter test --no-pub test/batch_a_security_test.dart`: PASS, exit 0 (5 tests).
- `flutter test --no-pub test/call_duration_policy_test.dart`: PASS, exit 0 (2 tests).
- `flutter test --no-pub test/adult_eligibility_test.dart`: PASS, exit 0 (3 tests).
- `flutter test --no-pub test/discover_screen_test.dart`: PASS, exit 0 (7 tests, including Discover content and empty-state cases).
- `flutter analyze --no-pub`: NOT VERIFIED; interrupted at 5 minutes with no diagnostics, exit 1 due interruption.
- SQL tests and other feature suites: NOT RUN in this pass.

No feature is marked PASS solely because source or a screen exists. Two-device call, media and notification flows require real test accounts/devices and were not exercised.

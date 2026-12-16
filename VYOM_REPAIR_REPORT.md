# VYOM Repair Report

**Audit date:** 2026-12-16  
**Repository version:** `1.0.3+4`  
**Android application ID:** `com.connect.vyom`  
**Scope:** local repository, code, migrations, tests, Android configuration, and Admin Panel. No production Supabase or Cloudflare changes were made.

## Release verdict

**NOT READY.** The final Flutter test suite passed, but `flutter analyze` did not complete, the release APK build is still being verified, the production admin security fix and R2 migrations have not been deployed, and live backend plus physical-device checks were unavailable. Do not release this checkout as production-ready until those blockers are closed.

No production users, profiles, posts, media, database rows, or storage objects were changed or deleted. No Edge Function was deployed. No migration was applied.

## Prioritized findings

| Priority | Finding and root cause | Fix / status |
|---|---|---|
| P0 | Admin API previously reached service-role operations without first checking the caller's authenticated admin role. | API now validates the bearer session and `vyom_is_admin_v1()` before using server-side service credentials; unauthenticated GET and POST both returned HTTP 401 locally. **FIXED — VERIFICATION PENDING** (production deployment and authorized-role check remain). |
| P1 | Explore mapping preferred `media_url` and missed new R2 references saved in `media_object_key`; media authorization also needed to preserve public-vs-Circle visibility. | Reads prefer `media_object_key`, fall back to legacy `media_url`, and the proposed helper delegates visibility to the existing Explore policy. New posts write both reference columns during rollout. **FIXED — VERIFICATION PENDING** (migration and deployed Edge Function required). |
| P1 | R2 signed URLs were cached much longer than their 60-second validity; media could fail after the URL expired, particularly on playback. | R2 URL cache lifetime is now bounded below the signature expiry, playback refreshes the URL, and audio MIME/signature checks cover WAV/OGG. **FIXED AND VERIFIED** by targeted and full Flutter tests; live R2 delivery remains unverified. |
| P1 | Voice intro upload/removal still used Supabase Storage while the target architecture requires new media in R2. | New uploads use R2 with supported audio MIME types, failed database persistence attempts clean up the new object, and existing media references are preserved. Edge authorization and an adult-only route gate were added. **FIXED — VERIFICATION PENDING** (migration and function deployment required). |
| P1 | The production cause of `r2-media` HTTP 503 could not be correlated to Edge logs, database/RPC failures, or R2 operations from this environment. A 503 alone does not establish an R2 provider failure. | Added sanitized, categorized error logging to the local Edge Function. Root cause **BLOCKED BY EXTERNAL CONFIGURATION** (deployed logs and project access required). |
| P1 | Google Sign-In `ApiException: 10` cannot be resolved solely from repository files: package ID is correct and the configured Web client matches a local Firebase entry, but signing SHA fingerprints and Supabase provider settings cannot be confirmed here. | No OAuth IDs or fingerprints were invented or changed. **BLOCKED BY EXTERNAL CONFIGURATION** (verify debug, release and Play App Signing certificates, plus Supabase Google provider settings). |
| P1 | Teen eligibility and route isolation must remain enforced; live guardian-consent and profile-creation behavior was not testable against the connected backend. | Under-12 rejection, teen eligibility and adult-route blocking are covered by passing local tests; the voice-personality route is gated. **FIXED — VERIFICATION PENDING** for live signup/profile/guardian flows. |
| P1 | Voice/video calls, FCM delivery, Support ticket persistence/admin replies, and production RLS/RPC behavior require deployed service configuration and real accounts. | No live backend access or two-device test was available. **BLOCKED BY EXTERNAL CONFIGURATION**; no successful production behavior is claimed. |
| P1 | Play Billing is explicitly disabled in the app and the purchase-verification function returns unavailable; paid purchases cannot be represented as verified. | No billing success claim was made and no unsafe bypass added. **BLOCKED BY EXTERNAL CONFIGURATION** (Play Console product setup and server-side receipt verification are required). |
| P2 | Profile detail About cards could overflow at narrow widths, and profile prompts were omitted from that detail view. | Cards now constrain their width and display available prompts. **FIXED AND VERIFIED** by the final test suite. |
| P2 | Legacy BARG pseudo-identifiers could be treated as followable user IDs; some badge fields were not normalized. | Follow eligibility now requires UUID IDs and legacy badge fields are recognized. **FIXED AND VERIFIED** by the final test suite. |
| P2 | Current Android Gradle Plugin, Gradle and Kotlin versions emit Flutter warnings that support will be dropped in a future Flutter release. | No version upgrade was made because it is not needed for the observed build and could change the release toolchain. **NOT FIXED**; schedule a separate toolchain upgrade. |

## Implementation details

- **Admin Panel:** server API authorization precedes service-role use; browser auth uses only the public Supabase URL and anon key, sends the user's bearer token, and disables response caching.
- **Explore and community posts:** supports current R2 object keys and legacy media URLs; public posts continue to use the existing public visibility decision, while Circle access remains membership-controlled. Proposed SQL adds the nullable reference column and an authenticated media-read authorization function.
- **R2 media:** signed-URL caching now respects short expiries; audio validation covers WAV/OGG; existing Supabase Storage media is not moved or deleted. A repository scan found no active Flutter upload path writing new user media to Supabase Storage; legacy reads/removals remain for compatibility.
- **Voice intros:** future uploads use R2. Existing voice-intro rows/objects are not migrated or deleted.
- **Teen safety:** local eligibility tests cover ages 11, 12, 13, 17, and 18, birthday boundaries and route blocking. Real guardian verification was not exercised.
- **Test maintenance:** widget tests were corrected to inspect content actually rendered, wait for animations/timers, and scroll targeted content into view; behavior tests were added for Explore references and R2 URL expiry.
- **Formatting:** the required formatter initially found existing formatting differences and reformatted 70 tracked Dart files. The final format check reports no remaining formatting changes.

## Verification results

| Command/check | Result |
|---|---|
| `flutter pub get` | **PASS, exit 0.** Dependencies resolved; 70 packages have newer versions outside current constraints. |
| `dart format --output=none --set-exit-if-changed lib test` | **PASS, exit 0.** 303 Dart files checked; 0 changes needed on final check. |
| `flutter analyze` | **INCOMPLETE, exit 1 after manual interruption.** It remained at `Analyzing Vyom...` for several minutes without diagnostics. A second targeted analyzer attempt also stalled. This is not a pass. |
| `flutter test --no-pub --concurrency=1` | **PASS, exit 0.** Final full run: all 235 tests passed. |
| Admin Panel `tsc --noEmit` | **PASS, exit 0.** |
| Admin Panel `npm run build` | **PASS, exit 0.** Next.js production build completed. |
| Local Admin API unauthenticated GET and POST | **PASS.** Both returned HTTP 401 with `private, no-store`; authenticated admin/non-admin paths were not tested against Supabase. |
| `git diff --check` | **PASS, exit 0.** Git reported expected LF-to-CRLF conversion warnings on the Windows checkout. |
| Supabase Edge Function tests | **NOT RUN.** Deno is not installed in the environment. |
| SQL / pgTAP tests | **NOT RUN.** No local disposable PostgreSQL/Supabase environment or `psql`/Supabase CLI is available. Tests were added but not executed. Production SQL was not run. |
| `flutter build apk --release` | **IN PROGRESS at report creation.** Gradle entered `assembleRelease` and emitted toolchain support warnings. Final exit code and artifact verification must be appended before release acceptance. |
| `flutter build appbundle --release` | **NOT RUN.** |
| Device/integration checks | **NOT RUN.** No integration-test directory or two-device environment was available. No physical-device behavior is claimed. |

## Backend and release actions still required

### SQL migrations prepared, not executed

- [`20261216100000_r2_voice_intro_assets.sql`](./supabase/migrations/20261216100000_r2_voice_intro_assets.sql): adds the `voice_intro` media purpose and authenticated adult-only upload/read authorization.
- [`20261216110000_explore_media_reference_compat.sql`](./supabase/migrations/20261216110000_explore_media_reference_compat.sql): adds nullable `community_posts.media_object_key` and authenticated authorization for R2 media reads through existing post visibility rules.
- SQL checks are in [`r2_voice_intro_access.test.sql`](./supabase/tests/r2_voice_intro_access.test.sql) and [`explore_media_reference_access.test.sql`](./supabase/tests/explore_media_reference_access.test.sql); run them only against a disposable local database before deployment.

### Edge Functions changed locally, not deployed

- [`r2-media/index.ts`](./supabase/functions/r2-media/index.ts)
- [`_shared/r2_media_storage.ts`](./supabase/functions/_shared/r2_media_storage.ts)

Deploy only after reviewing the migrations, verifying production environment variables without exposing their values, and validating the new authorization helpers in a disposable environment. Inspect deployed Edge logs to establish the actual 503 cause. No bucket, CDN, secret, or R2 account setting was modified.

### External and device checks

- Verify OAuth fingerprints against the actual debug, release and Play App Signing certificates; confirm Firebase and Supabase Google provider configuration.
- Run signup/login/session persistence, profile creation, DOB/guardian checks, media upload/read/delete, Explore public/Circle access, chat attachments, support/admin replies, and notifications with test accounts.
- Verify TURN credentials and signaling, then place a real two-device voice/video call and verify FCM delivery.
- Verify Play Billing only after Play Console configuration and server-side purchase verification are available.
- Inspect release APK/AAB signatures, manifest permissions and network security; launch on physical devices and exercise crash-free startup.

## Exact files changed

New report file is not included in this list. In addition to the functional changes described above, the 70 tracked Dart files below were included in the final formatting pass.

### Admin Panel

- [`admin_panel/src/app/api/admin/route.ts`](./admin_panel/src/app/api/admin/route.ts)
- [`admin_panel/src/app/page.tsx`](./admin_panel/src/app/page.tsx)
- [`admin_panel/src/lib/supabaseBrowser.ts`](./admin_panel/src/lib/supabaseBrowser.ts)

### Flutter application

- [`lib/core/routes/app_routes.dart`](./lib/core/routes/app_routes.dart)
- [`lib/core/services/database_service.dart`](./lib/core/services/database_service.dart)
- [`lib/core/services/storage_media_service.dart`](./lib/core/services/storage_media_service.dart)
- [`lib/core/utils/profile_completion.dart`](./lib/core/utils/profile_completion.dart)
- [`lib/core/widgets/adult_only_route_gate.dart`](./lib/core/widgets/adult_only_route_gate.dart)
- [`lib/core/widgets/experience/vyom_experience_scaffold.dart`](./lib/core/widgets/experience/vyom_experience_scaffold.dart)
- [`lib/core/widgets/images/vyom_network_image.dart`](./lib/core/widgets/images/vyom_network_image.dart)
- [`lib/core/widgets/navigation/vyom_app_drawer.dart`](./lib/core/widgets/navigation/vyom_app_drawer.dart)
- [`lib/features/auth/screens/splash_screen.dart`](./lib/features/auth/screens/splash_screen.dart)
- [`lib/features/auth/widgets/cosmic_splash/galaxy_painter.dart`](./lib/features/auth/widgets/cosmic_splash/galaxy_painter.dart)
- [`lib/features/auth/widgets/email_auth_bottom_sheet.dart`](./lib/features/auth/widgets/email_auth_bottom_sheet.dart)
- [`lib/features/chat/screens/conversation_games_screen.dart`](./lib/features/chat/screens/conversation_games_screen.dart)
- [`lib/features/chat/screens/individual_chat_screen.dart`](./lib/features/chat/screens/individual_chat_screen.dart)
- [`lib/features/codex/screens/codex_screen.dart`](./lib/features/codex/screens/codex_screen.dart)
- [`lib/features/community/models/community_feed_post_model.dart`](./lib/features/community/models/community_feed_post_model.dart)
- [`lib/features/community/screens/community_screen.dart`](./lib/features/community/screens/community_screen.dart)
- [`lib/features/community/screens/create_post_screen.dart`](./lib/features/community/screens/create_post_screen.dart)
- [`lib/features/community/screens/vip_events_screen.dart`](./lib/features/community/screens/vip_events_screen.dart)
- [`lib/features/community/widgets/interest_categories_section.dart`](./lib/features/community/widgets/interest_categories_section.dart)
- [`lib/features/community/widgets/recommended_communities_section.dart`](./lib/features/community/widgets/recommended_communities_section.dart)
- [`lib/features/connections/screens/speed_dating_screen.dart`](./lib/features/connections/screens/speed_dating_screen.dart)
- [`lib/features/date_planner/screens/date_planner_screen.dart`](./lib/features/date_planner/screens/date_planner_screen.dart)
- [`lib/features/discover/screens/discover_screen.dart`](./lib/features/discover/screens/discover_screen.dart)
- [`lib/features/discover/screens/top_creators_screen.dart`](./lib/features/discover/screens/top_creators_screen.dart)
- [`lib/features/elite/screens/experiences_hub_screen.dart`](./lib/features/elite/screens/experiences_hub_screen.dart)
- [`lib/features/experiences/screens/advanced_match_insights_screen.dart`](./lib/features/experiences/screens/advanced_match_insights_screen.dart)
- [`lib/features/experiences/screens/daily_question_screen.dart`](./lib/features/experiences/screens/daily_question_screen.dart)
- [`lib/features/experiences/screens/private_discovery_mode_screen.dart`](./lib/features/experiences/screens/private_discovery_mode_screen.dart)
- [`lib/features/experiences/screens/profile_insights_screen.dart`](./lib/features/experiences/screens/profile_insights_screen.dart)
- [`lib/features/experiences/screens/profile_studio_screen.dart`](./lib/features/experiences/screens/profile_studio_screen.dart)
- [`lib/features/experiences/screens/shared_interest_rooms_screen.dart`](./lib/features/experiences/screens/shared_interest_rooms_screen.dart)
- [`lib/features/experiences/screens/voice_personality_screen.dart`](./lib/features/experiences/screens/voice_personality_screen.dart)
- [`lib/features/experiences/screens/vyom_wrapped_screen.dart`](./lib/features/experiences/screens/vyom_wrapped_screen.dart)
- [`lib/features/experiences/services/advanced_experiences_service.dart`](./lib/features/experiences/services/advanced_experiences_service.dart)
- [`lib/features/explore/screens/explore_screen.dart`](./lib/features/explore/screens/explore_screen.dart)
- [`lib/features/explore/utils/community_post_media_reference.dart`](./lib/features/explore/utils/community_post_media_reference.dart)
- [`lib/features/help/screens/support_helpdesk_screen.dart`](./lib/features/help/screens/support_helpdesk_screen.dart)
- [`lib/features/main_shell.dart`](./lib/features/main_shell.dart)
- [`lib/features/onboarding/screens/quick_signup_setup_screen.dart`](./lib/features/onboarding/screens/quick_signup_setup_screen.dart)
- [`lib/features/onboarding/screens/step02_age_eligibility_screen.dart`](./lib/features/onboarding/screens/step02_age_eligibility_screen.dart)
- [`lib/features/onboarding/widgets/onboarding_scaffold.dart`](./lib/features/onboarding/widgets/onboarding_scaffold.dart)
- [`lib/features/privacy/screens/privacy_center_screen.dart`](./lib/features/privacy/screens/privacy_center_screen.dart)
- [`lib/features/profile/screens/claim_barg_profile_screen.dart`](./lib/features/profile/screens/claim_barg_profile_screen.dart)
- [`lib/features/profile/screens/edit_profile_screen.dart`](./lib/features/profile/screens/edit_profile_screen.dart)
- [`lib/features/profile/screens/profile_detail_screen.dart`](./lib/features/profile/screens/profile_detail_screen.dart)
- [`lib/features/profile/screens/profile_management_screen.dart`](./lib/features/profile/screens/profile_management_screen.dart)
- [`lib/features/profile/screens/profile_screen.dart`](./lib/features/profile/screens/profile_screen.dart)
- [`lib/features/profile/screens/public_profile_view_screen.dart`](./lib/features/profile/screens/public_profile_view_screen.dart)
- [`lib/features/profile/widgets/vyom_profile_section_card.dart`](./lib/features/profile/widgets/vyom_profile_section_card.dart)
- [`lib/features/profile/widgets/vyom_username_pill.dart`](./lib/features/profile/widgets/vyom_username_pill.dart)
- [`lib/features/vibe/screens/vibe_screen.dart`](./lib/features/vibe/screens/vibe_screen.dart)
- [`lib/features/vyom_ai/screens/ai_chat_assistant_screen.dart`](./lib/features/vyom_ai/screens/ai_chat_assistant_screen.dart)
- [`lib/features/vyom_ai/screens/vyom_ai_screen.dart`](./lib/features/vyom_ai/screens/vyom_ai_screen.dart)

### Supabase code and migrations

- [`supabase/functions/_shared/r2_media_storage.ts`](./supabase/functions/_shared/r2_media_storage.ts)
- [`supabase/functions/r2-media/index.ts`](./supabase/functions/r2-media/index.ts)
- [`supabase/migrations/20261216100000_r2_voice_intro_assets.sql`](./supabase/migrations/20261216100000_r2_voice_intro_assets.sql)
- [`supabase/migrations/20261216110000_explore_media_reference_compat.sql`](./supabase/migrations/20261216110000_explore_media_reference_compat.sql)
- [`supabase/tests/explore_media_reference_access.test.sql`](./supabase/tests/explore_media_reference_access.test.sql)
- [`supabase/tests/r2_voice_intro_access.test.sql`](./supabase/tests/r2_voice_intro_access.test.sql)

### Tests

- [`test/advanced_experiences_hub_test.dart`](./test/advanced_experiences_hub_test.dart)
- [`test/barg_identity_unification_test.dart`](./test/barg_identity_unification_test.dart)
- [`test/batch1_batch2_regression_test.dart`](./test/batch1_batch2_regression_test.dart)
- [`test/community_post_media_reference_test.dart`](./test/community_post_media_reference_test.dart)
- [`test/community_ui_and_media_test.dart`](./test/community_ui_and_media_test.dart)
- [`test/cosmic_splash_screen_test.dart`](./test/cosmic_splash_screen_test.dart)
- [`test/discover_image_enhancement_test.dart`](./test/discover_image_enhancement_test.dart)
- [`test/discover_screen_test.dart`](./test/discover_screen_test.dart)
- [`test/ecosystem_widgets_test.dart`](./test/ecosystem_widgets_test.dart)
- [`test/explore_post_and_chat_media_final_test.dart`](./test/explore_post_and_chat_media_final_test.dart)
- [`test/privacy_center_screen_test.dart`](./test/privacy_center_screen_test.dart)
- [`test/profile_enhancement_test.dart`](./test/profile_enhancement_test.dart)
- [`test/storage_media_service_test.dart`](./test/storage_media_service_test.dart)
- [`test/teen_mode_12_plus_test.dart`](./test/teen_mode_12_plus_test.dart)
- [`test/ui_ux_remediation_test.dart`](./test/ui_ux_remediation_test.dart)

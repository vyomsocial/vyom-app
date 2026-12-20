# VYOM Final Remediation and Release Build Report

**Verification date:** 2026-12-20
**Current branch:** `fix/notification-and-support-routing`
**Disposition:** **BUILD FAILED / RELEASE BLOCKED**

## Summary

This report records completed source remediation and only the commands/results
actually verified. It does not claim a current APK/AAB build, deployed
Supabase migration, production Edge Function deployment, or physical-device
test success.

## Pre-build configuration

- Flutter package version: `1.0.3+4`
- Android application ID: `com.connect.vyom`
- Android compile/target SDK configuration: inherited through `flutter.*`
- Min SDK: inherited through `flutter.minSdkVersion`
- Release R8: enabled (`isMinifyEnabled = true`)
- Release resource shrinking: enabled (`isShrinkResources = true`)
- Existing upload keystore: `android/app/upload-keystore.jks`
- Existing signing alias: `upload`
- Keystore and `android/key.properties` were not created, replaced, renamed,
  modified, or displayed.
- Keystore and alias presence were confirmed without printing password values.
- `.geoapify.json` status: present and the required key was confirmed
  non-empty. The key value was not displayed.
- Firebase `google-services.json` contains the `com.connect.vyom` package and
  the previously recorded upload SHA-1 was found.
- Git tracked-secret check found no tracked `android/key.properties`,
  `android/app/upload-keystore.jks`, or `.geoapify.json`.
- Existing upload certificate fingerprints previously verified:
  - SHA-1: `2b9df932492454ee3ed1444f6a7706f45de59908`
  - SHA-256: `816cbfbe26eb350bb6c8ac83f2e178177bf27d34e0b775b35eb589e870de8734`
- Version-code progress remains `4`; no release version bump was made because
  no verified fresh release build was completed.

## Completed source changes

### Admin Panel

- `admin_panel/src/app/api/admin/route.ts`
  - Overview reads now fail when analytics, remote configuration, users,
    claims, or AI configuration queries fail.
  - Remote configuration and user mutations verify that a target row was
    affected.
  - Review and AI mutation requests validate required values.
  - Support reply, note, and status mutations now use permission-checked
    Supabase RPCs instead of direct service-role table mutations.
  - Support search validates length/characters and escapes wildcard characters.
- `admin_panel/src/app/guardian-consent/verify/page.tsx`
  - Removed an impossible `"working"` status comparison from the verified-state
    revoke button, which caused Next.js typecheck failure.
- `admin_panel/src/lib/supabaseAdmin.ts`
  - Retains server-only service-role credential handling.

### Age eligibility

- `supabase/migrations/20261218135700_unify_legacy_dob_verification.sql`
  - Added a local migration that makes legacy `verify_my_adult_dob_v1` delegate
    to `verify_my_dob_v2`, eliminating the 18+-only mismatch.
- `supabase/tests/age_verification_and_child_safety.test.sql`
  - Updated legacy-RPC expectations for under-12 and teen/guardian behavior.
- Existing `AdultEligibility`, `AdultOnlyRouteGate`, and guarded route code
  preserve under-12 rejection, Teen Mode 12-17, adult-only route blocking,
  and guardian consent states.
- Existing server pgTAP coverage remains for under-12, teen/adult bracket,
  guardian consent, and adult-only RLS.

### Calling and Edge Functions

- `supabase/functions/call-turn-credentials/index.ts`
  - Added fail-closed handling for rate-limit RPC errors and unexpected RPC
    return values.
- `supabase/functions/send-incoming-call-notification/index.ts`
  - Added fail-closed handling for dismiss rate-limit RPC errors and unexpected
    RPC return values.
- `supabase/functions/ai-wingman/index.ts`
  - Removed the success-shaped canned-answer fallback.
  - Missing provider credentials, unavailable rate-limit enforcement, provider
    HTTP failures, and unusable responses now return explicit error statuses.
- `lib/core/services/ai_service.dart`
  - Removed the Flutter scripted fallback for provider or consent failures.
  - Provider/consent failures now throw `AiServiceException`.
- `test/ai_service_test.dart`
  - Updated the conversation test to require a real consent failure instead of
    a fake template success.

### Usability and repository cleanup

- `lib/core/services/database_service.dart`
  - Removed the unused `_removeSwipeAction` declaration identified during the
    audit; no call site depended on it.
- Existing R2 upload implementation remains in
  `lib/core/services/storage_media_service.dart` and `r2-media`.
- Legacy Supabase Storage compatibility remains for existing media references.
  The remaining direct legacy calls are a delete path and legacy voice-intro
  compatibility path; no existing R2/Supabase objects were deleted or migrated.

## Verification commands and results

### Completed and verified

1. Dart formatting:
   - A previously completed run returned:
     `Formatted 311 files (0 changed)`.
   - This result predates the final source edits and is therefore not a current
     full formatting result.
2. Admin Panel unit tests:
   - `Push-Location .\admin_panel; npm.cmd test`
   - Exit `0`
   - 5 tests passed, 0 failed.
3. Admin Panel production build:
   - `Push-Location .\admin_panel; npm.cmd run build`
   - Exit `0`
   - Compiled successfully, typechecked successfully, and generated all routes.
   - The successful build occurred after removing the guardian-page type
     comparison.
4. Admin mutation, edge/auth, support, age, R2, and calling code were inspected
   locally. Existing pgTAP files cover the relevant database areas.

### Not completed or blocked

- Full Dart format check after the final edits: **not completed** because
  PowerShell became unavailable in the command runner.
- Flutter analyzer: **not completed** in this final pass.
- Focused Flutter tests: **not completed** in this final pass.
- Complete Flutter test suite: **not completed** in this final pass.
- Supabase CLI/Edge Function/Deno tests: unavailable (`supabase` and `deno`
  were not installed).
- Production migration deployment or migration-history mutation: not
  performed and not authorized.
- Android APK/AAB build: not completed because PowerShell/Gradle command
  execution became unavailable.
- APK `apksigner` verification: not performed on a fresh artifact.
- AAB `jarsigner` verification: not performed on a fresh artifact.
- Android device/runtime testing: not performed (`adb` unavailable).
- Physical call testing: blocked; no two-device evidence.
- Production Edge Function deployment configuration: not verified.
- Production RLS/Storage/live RPC behavior: not verified.

## Artifact status

No newly built current-source APK or AAB is claimed.

- Expected APK:
  `build\app\outputs\flutter-apk\app-release.apk`
- Expected AAB:
  `build\app\outputs\bundle\release\app-release.aab`
- Both artifact paths remain unverified from this final pass.

## Release blockers

1. Fresh full Flutter format/analyze/test/build evidence is unavailable due to
   command-runner PowerShell failure.
2. Signed current-source APK and AAB were not built or verified.
3. Production Supabase migration/deployment status remains unverified.
4. Production call TURN, FCM, and notification configuration remains unverified.
5. Physical-device login/signup/profile/feed/upload/chat/call/permission
   testing remains unverified.
6. Admin/support user-to-admin-to-user flow was implemented and statically
   inspected, but end-to-end production runtime evidence is unavailable.
7. Billing remains explicitly disabled and out of scope.
8. Play Console Data Safety, app access, age/content declarations, child-safety
   declarations, Privacy Policy, and reviewer setup require operator verification.

## Final verdict

**BUILD FAILED**

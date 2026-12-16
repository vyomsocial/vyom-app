# VYOM App Audit

**Audit date:** December 6, 2026  
**Scope:** Flutter client, Android configuration, Supabase Edge Functions and migrations, available tests, and existing verification reports.  
**Verdict:** **Closed-beta candidate only; not approved for public release.**

## Executive summary

The current source is more complete than several older audit reports suggest: it includes Supabase authentication and data services, WebRTC call/signaling code, Firebase call notifications, protected-media handling, and server-side Edge Functions. Older claims that calling or push notifications are entirely simulated are stale.

However, source code and local tests do not establish that the database migrations are deployed, the remote policies are correct, calls work across real networks, account deletion removes all user data, or the release artifact is correctly signed. Google Play Billing is explicitly not implemented. Do not treat the app as production-ready until the release gates below are cleared.

## Confirmed strengths

- Android manifest declares camera, microphone, approximate location, notification, and foreground-call permissions.
- Android Gradle configuration applies the Google Services plugin and uses `com.connect.vyom`.
- Authentication uses Supabase PKCE; Google sign-in exchanges an ID token.
- WebRTC call control and private Realtime signaling are present in source. TURN credential retrieval is implemented server-side.
- Firebase Messaging and local notifications have incoming-call handling and token registration code.
- The client uses short-lived signed URLs for protected media. Storage and Realtime policy migrations include ownership, participant, and block-aware checks.
- Account deletion calls an authenticated Edge Function; AI provider requests are routed through an Edge Function rather than embedding a provider credential in the Flutter client.
- The workspace contains 201 Dart files, 23 Dart test files, Supabase migrations, Edge Functions, and a pgTAP test file.

## Findings and release risks

| Priority | Finding | Evidence and impact | Required action |
|---|---|---|---|
| **P1** | Google Play Billing is not implemented | [`pubspec.yaml`](pubspec.yaml) has no billing SDK. [`paywall_screen.dart`](lib/features/subscriptions/screens/paywall_screen.dart) explicitly says “Coming Soon.” Subscription prices and auto-renewal copy can be mistaken for a purchasable product. | Before selling subscriptions, integrate Play Billing, verify purchases server-side, implement restore/entitlement flows, and remove misleading purchase claims until then. |
| **P1** | Migration history and deployment are unresolved | Two files share migration version `202612030001`. The December 5 verification report says applied histories are unknown and SQL/pgTAP was not run. Newer chat, media, and bucket migrations also have no confirmed remote rollout. | Reconcile every environment’s migration history with its operator before changing either duplicate. Apply/test forward migrations in a disposable database and staging; verify deployed Storage and Realtime policies. |
| **P1** | Account-deletion completeness is unverified | [`delete-account/index.ts`](supabase/functions/delete-account/index.ts) deletes the authenticated Supabase Auth user. The function itself does not explicitly remove Storage objects; database cascades and media cleanup are not proven by this source. | Test deletion end-to-end in staging. Confirm profile/related-row cascades, media-object cleanup, session invalidation, and that the user cannot access data afterward. |
| **P1** | Calling reliability still needs operator and device verification | WebRTC and call signaling are implemented, but repository reports say TURN rotation scheduling and real-device/NAT/network-switch tests are unverified. Calls may fail on restrictive networks if TURN credentials or rotation are unavailable. | Confirm Edge Function secrets and an external TURN rotation schedule. Test two-user calls on Wi-Fi/mobile, backgrounding, permission denial, network changes, and cleanup. |
| **P1** | Release artifact and signing are not currently verified | The December 5 release continuation report says the retrying APK build was still pending. Gradle only configures release signing when `android/key.properties` and its keystore are present; the current file set does not prove a signed store artifact exists. | Build the release APK/AAB in a working Flutter environment and verify package/version, signature, install/launch, and Play App Signing configuration. |
| **P2** | Shared photo/reel upload cap may not meet product needs | [`202612060003_photos_bucket_upload_limits.sql`](supabase/migrations/202612060003_photos_bucket_upload_limits.sql) enforces 10 MB on the shared `photos` bucket, including videos. This can prevent larger reels even when their duration is within the picker limit. | Obtain product approval for 10 MB reels or define a separate bucket/limit. Verify actual Storage enforcement in staging. |
| **P2** | Full static-analysis warnings remain in the latest recorded run | The December 5 reports record three `flutter analyze` warnings: unused imports in `speed_dating_screen.dart` and `secret_crush_screen.dart`, and an unused private method in `profile_detail_screen.dart`. This audit could not reproduce the run. | Re-run analysis in a working SDK environment and clear or formally accept the warnings. |
| **P2** | README is materially out of date | [`README.md`](README.md) describes the old `com.yourcompany.vyom` package and a mostly mock/future-backend architecture, while the current Android configuration and source use `com.connect.vyom` and include Supabase, WebRTC, and Firebase services. | Update setup, architecture, run/build instructions, and package identifiers to match the current project. |
| **P2** | Client configuration requires external restriction checks | [`supabase_constants.dart`](lib/core/constants/supabase_constants.dart) contains the Supabase URL, public anon key, and OAuth client IDs. These are client-side identifiers, not evidence of a service-role secret. Their safety depends on RLS and provider-side restrictions. | Confirm no service-role/provider secret is in the client or build artifacts; restrict Google/Geoapify credentials where applicable and verify RLS is the authorization boundary. |

## Verification status

The latest available verification notes are dated December 5, 2026; they are evidence from the prior run, not a fresh run for this audit:

- Serial Flutter test suite: **93 tests passed**.
- Targeted Dart analysis: passed for the modified files in that run.
- Full `flutter analyze`: three warnings listed above.
- pgTAP: 87 assertions were counted statically, but SQL tests were **not executed**.
- Remote Supabase, Storage, Realtime, TURN scheduling, and physical-device behavior: **not verified**.
- Release APK retry, signature, and metadata: **not verified**.

I could not rerun Flutter commands in this audit session because PowerShell was unavailable, and the workspace is not a Git repository, so a clean baseline/diff could not be established.

## Recommended release order

1. Reconcile duplicate migration versions and validate the full migration chain plus pgTAP in a disposable local environment.
2. Deploy to staging and test RLS, Storage, Realtime, block behavior, and account deletion with separate test accounts.
3. Confirm TURN configuration/rotation and run real-device call, permission, background, and network-change tests.
4. Decide whether subscriptions are part of this release; integrate billing or remove purchase/renewal claims.
5. Resolve the 10 MB reel limit and update the README.
6. Run `flutter analyze`, `flutter test --concurrency=1`, and a signed release build; retain artifact and device-test evidence.

**Final assessment:** Suitable for controlled beta only after environment-specific checks. Public release should remain blocked until the P1 items are verified and the product accepts or resolves the subscription and media-upload limitations.

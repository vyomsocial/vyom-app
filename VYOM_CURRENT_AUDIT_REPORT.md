# VYOM - Current Source and Release Audit

> **Superseded on December 6, 2026:** Use [VYOM_APP_AUDIT_2026-12-06.md](VYOM_APP_AUDIT_2026-12-06.md) as the current audit. This December 5 snapshot is retained for history. In particular, its statements that WebRTC and Firebase Messaging dependencies were absent are outdated: call-control, signaling, and call-notification code now exist. Their deployment and device behavior remain unverified.

**Audit date:** December 5, 2026  
**Scope:** Flutter client, Android configuration, Supabase configuration, test inventory, and existing audit artifacts  
**Verdict:** **CLOSED-BETA CANDIDATE - NOT PUBLIC-STORE READY**

## 0. Fresh Audit Reconciliation

The workspace contained contradictory older reports:

- Some older audits claimed `54.4/100` and "PRE-ALPHA PROTOTYPE".
- Other reports claimed `100% route/UI readiness`, "bug-free", closed-beta readiness, and resolved release infrastructure.
- The current source confirms that navigation, permissions, Supabase services, test files, and APK build artifacts are much more mature than the first group, but also confirms that billing and live calling remain explicitly incomplete. Therefore, the "bug-free/100% ready" claims are not supportable.

**Fresh source evidence:**

- 78 named route constants are declared.
- 21 focused Dart test files are present.
- 23 Supabase migration SQL files are present.
- Supabase migrations include RLS-policy evidence across chat, reporting, follows, community, remote config, storage, and discovery areas.
- APK build variants exist under `build/app/outputs/flutter-apk/`.
- No Android App Bundle (`.aab`) artifact was found.
- No RTC or billing SDK dependency was found.

## 1. Executive Summary

The current VYOM workspace is substantially more complete than the older "pre-alpha" audit documents. Android permissions, the Google Services plugin, account deletion, edge functions, and a focused test suite are now present. However, live calling, Google Play Billing, complete push notification infrastructure, store OAuth verification, and device-level validation remain unfinished.

This report supersedes the readiness claims in older reports where they conflict with the current source. It is based on direct source inspection; `flutter analyze`, `flutter test`, and physical-device tests could not be executed because the available shell runner could not launch PowerShell or expose a working terminal process.

| Area | Current assessment | Score |
|---|---|---:|
| UI and navigation | Polished, modular, and route coverage is broad | 82/100 |
| Flutter architecture | Feature-first structure with services and repositories | 78/100 |
| Supabase integration | Profiles, auth, storage, reporting, chat, and functions are implemented | 68/100 |
| Security and privacy | Improved deletion and permissions, but keys and production controls need hardening | 58/100 |
| Calling and monetization | UI simulation only; no live RTC or billing SDK | 25/100 |
| Release readiness | Android build configuration exists, but external store prerequisites remain | 55/100 |
| **Overall** | **Closed-beta candidate** | **61/100** |

## 2. Positive Findings Confirmed in Current Source

1. The Android manifest includes Internet, camera, microphone, coarse location, and vibration declarations.
2. `com.google.gms.google-services` is applied in the app Gradle configuration.
3. Release signing is conditional and validates `android/key.properties` plus the configured keystore when release signing is explicitly enabled.
4. `AppPermissionService` provides just-in-time and signup permission flows for location, camera, microphone, and gallery access.
5. Account deletion calls the Supabase `delete-account` Edge Function and only signs out after a successful response.
6. Supabase Edge Functions exist for account deletion and AI wingman processing.
7. `.geoapify.json` is excluded by `.gitignore`.
8. The workspace contains 21 Dart test files covering widgets, services, rankers, AI, subscriptions, privacy, onboarding, and feed behavior.
9. Route generation includes fallback handling for invalid route arguments.
10. The `README.md`, package manifest, and Android configuration are aligned with the current package ID `com.connect.vyom`.

## 3. High-Priority Findings

### H-1. Live voice and video calling are not implemented

- Evidence: `VoiceCallScreen` increments a local timer and requests microphone permission, but there is no RTC connection.
- Evidence: `VideoCallScreen` shows network images and controls local UI state, but it does not start a remote video stream.
- No Agora, WebRTC, LiveKit, Twilio, or equivalent calling dependency was found in `pubspec.yaml`.

**Impact:** Calling features are demonstrations, not communication services.

**Required remediation:** Integrate an RTC provider, implement channel authentication/token generation, wire mute/camera/speaker controls to actual media tracks, handle network and permission failures, and add call lifecycle tests.

### H-2. Google Play Billing is not implemented

- `PaywallScreen` displays an explicit "Coming Soon" dialog.
- `SubscriptionTiersScreen` reports that Google Play billing is unavailable.
- No `in_app_purchase`, RevenueCat, or Google Play Billing dependency was found.

**Impact:** No paid product can be purchased or entitlement-verified.

**Required remediation:** Create Play Console products, add the billing SDK or RevenueCat, verify purchases server-side, synchronize entitlements to Supabase, and add restore-purchase and subscription-state handling.

### H-3. Account deletion requires deployment and data-cascade verification

The client and Edge Function are implemented, but they cannot be considered production-complete until the function is deployed and database/media cleanup is verified.

**Required remediation:**

- Deploy `supabase/functions/delete-account`.
- Verify the service role key is configured only as an Edge Function secret.
- Verify deleting `auth.users` cascades or removes all profiles, matches, likes, chats, reports, media records, and Storage objects.
- Test deletion for the authenticated user and test that deleted users cannot remain signed in or access RLS-protected data.
- Add an audit trail that does not retain unnecessary personal information.

### H-4. Nearby-location coverage may be incomplete

The manifest declares `ACCESS_COARSE_LOCATION`, while location services support nearby discovery and distance-based experiences.

**Impact:** Accurate nearby matching and date venue sorting can degrade or fail where fine location is required.

**Required remediation:** Add `ACCESS_FINE_LOCATION` if precise in-use location is part of the product requirement. Keep it optional and permission-rationale based.

## 4. Medium-Priority Findings

### M-1. Secrets and public configuration need restrictions

- `supabase_constants.dart` contains the Supabase project URL and public client keys.
- `google-services.json` contains a Google API key.
- `.geoapify.json` contains a Geoapify key locally.

Supabase anon/publishable keys and Android Google API keys are client identifiers rather than service-role secrets. Nevertheless:

- Rotate or restrict the Geoapify key to approved Android application fingerprints and usage limits.
- Restrict the Google API key by Android package name and certificate SHA.
- Do not add a Supabase service-role key to the Flutter application.
- Retain RLS as the authorization boundary for every Supabase table and Storage bucket.

### M-2. Push notifications are not production-connected

No Firebase Messaging dependency or device-token registration workflow was confirmed. The existing notifications UI therefore may not receive app-closed or background push notifications.

**Required remediation:** Integrate FCM, store and refresh device tokens, add notification permissions, and create server-side notification events.

### M-3. Older audit documents contain stale contradictions

The older November audits claim that the manifest lacked camera/location permissions and that the Google Services plugin was missing, but current source contains both. The "production-ready/100% bug-free" claims also conflict with clear simulation and pending-billing code.

**Required remediation:** Mark superseded reports as historical or update their executive summaries. Use this report as the current baseline.

### M-4. Runtime validation is incomplete

The test suite exists, but the current session could not run `flutter analyze`, `flutter test`, or an Android build because the shell runner was unavailable.

**Required remediation:** Run at least:

```powershell
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=.geoapify.json
flutter build appbundle --release --dart-define-from-file=.geoapify.json
```

## 5. Security and Privacy Checklist

| Control | Status | Notes |
|---|---|---|
| Supabase auth session | Implemented | OAuth and email flows exist |
| RLS policies | Partially verifyable | Migration files exist; live policy audit is still required |
| Account deletion | Implemented client-side | Edge deployment and cascade cleanup still require live verification |
| Runtime permissions | Implemented | JIT permission manager exists |
| Service-role credential separation | Good in source | Service role belongs only in Edge Function secrets |
| Client API-key restrictions | Needs external verification | Geoapify, Google OAuth, and Play signing fingerprints must be restricted |
| Data export | UI may exist | Live export contents and deletion timing require backend verification |
| Push notification privacy | Not implemented | Device-token lifecycle is required |

## 6. Release Gate

Do not publicly release until all of the following are complete:

1. Live RTC calling or clearly remove calling as a promised feature.
2. Play Billing integration or remove all subscription purchasing promises.
3. Deployed and verified account deletion with cascading cleanup.
4. Supabase RLS, Storage, Edge Function, and live migration verification.
5. Fine-location permission if precise nearby matching remains a requirement.
6. Geoapify and Google API key restrictions.
7. Google Play App Signing SHA-1 registration for store OAuth builds.
8. `flutter analyze` and `flutter test` pass in the current environment.
9. Release APK/AAB install and sign-in tests on Android 11-15 physical devices.
10. Camera, microphone, location, deep-link, background notification, and account-deletion end-to-end tests.

## 7. Final Verdict

**VYOM is suitable for controlled closed-beta testing after its backend and external credentials are confirmed,** but it is not ready for public Play Store release.

The UI and navigation are mature, the Supabase foundation is substantial, and the older critical Android manifest and Google Services gaps are already resolved in current source. The two most important product blockers remain live calling and real subscriptions. Account deletion is present but still needs deployment and cascade verification.

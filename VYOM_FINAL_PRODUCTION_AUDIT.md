# VYOM Final Production Remediation Audit

**Audit date:** December 6, 2026  
**Package:** `com.connect.vyom`  
**Baseline verdict:** Closed-beta candidate only; not approved for public release.

## Remediation summary

| Area | Classification | Evidence |
|---|---|---|
| Package ID consistency | FIXED | Android, Firebase, OAuth constants, and Flutter app constants use `com.connect.vyom`. |
| Static analysis | VERIFIED | `flutter analyze` completed with no issues. |
| Flutter formatting | VERIFIED | `dart format .` completed; the package-ID follow-up was also formatted. |
| Flutter test suite | VERIFIED | Serial run passed 94 tests. |
| Billing/monetization | FIXED for current scope | No Billing SDK or fake purchase was introduced. Paywall and tier screens remove price/charge promises and explicitly state memberships are unavailable. |
| Account-deletion cleanup | FIXED in source | Storage objects are scoped by owner/conversation, push tokens are removed, and Auth deletion follows cleanup. Failures leave Auth deletion pending for retry. |
| Account-deletion isolation tests | VERIFIED | Three Node tests passed: scoped cleanup, Storage-failure fail-closed ordering, and push-token-failure fail-closed ordering. |
| Database migration inventory | BLOCKED | 36 repository migrations found. Two migration files share version `202612030001`; remote applied history is unknown and no remote migration was applied. |
| pgTAP | NOT TESTED remotely | The SQL plan declares 87 assertions and the static count found 87 calls. PostgreSQL, Supabase CLI, Docker, pgTAP runtime, and Deno were unavailable. |
| Storage/Realtime/RLS | REQUIRES OPERATOR ACTION | Repository policies and unit/static checks exist, but deployed policies, buckets, and WebSocket behavior remain unverified. |
| WebRTC and TURN | REQUIRES OPERATOR ACTION | Source includes private signaling and TURN credential retrieval. TURN rotation scheduling and real-network/device calling remain unverified. |
| Android signing | VERIFIED locally; Play identity blocked | Existing upload keystore/private-key entry is intact, with a valid 2026-2054 certificate. Local signing passwords were not reproduced here. Play Console upload-certificate identity and a store-signed artifact require operator verification. |
| Signing configuration | FIXED | Gradle now resolves `android/app/upload-keystore.jks` safely from `android/key.properties`; release signing can fail closed with `-PvyomReleaseSigning=true`. |
| Media storage limit | REQUIRES OPERATOR ACTION | The 10 MB shared `photos` limit remains unchanged. Product approval is required before increasing or introducing a separate reel bucket/limit. |
| README/environment docs | FIXED | Setup, Supabase, Edge Functions, Firebase, TURN, testing, signing, and build commands now match the current package and architecture. |
| Client secret scan | VERIFIED for source | No Supabase service-role key, AI-provider secret, TURN credential, Firebase private key, or signing password was found in Flutter source/assets. The AI code contains only an Edge-Function integration marker. |
| Staging/deploy | BLOCKED | No remote Supabase migration, Function deployment, or remote setting was changed. |
| Real-device/device build | NOT TESTED | No Android device or ADB tooling was available in the inspected session. |
| Debug/release APK/AAB | NOT VERIFIED — build blocked by stalled Gradle packaging | Debug APK builds were attempted twice and each stopped reporting Gradle progress after repeated no-output waits. No debug APK/release APK/AAB artifact was produced or verified in this session. |

## Safely completed changes

1. Updated `lib/core/constants/app_constants.dart` to `com.connect.vyom`.
2. Updated Android signing configuration to resolve the existing keystore location
   without replacing or regenerating it.
3. Removed misleading paid-tier prices and auto-renewal language from the
   paywall; paid memberships are explicitly unavailable.
4. Updated the tier comparison so paid plans are labelled "Coming soon".
5. Removed two unused imports and one genuinely unreferenced private widget.
6. Added owner-scoped Storage cleanup and retryable, auditable failure handling
   to the account-deletion Edge Function.
7. Added Node unit tests for account-deletion cleanup ordering and scoping.
8. Updated README, `.env.example`, release readiness, roadmap, Round 3, and
   storage reports.

## Account deletion implementation

The Edge Function authenticates the bearer token, enumerates the authenticated
user's conversations, removes only owner/conversation-scoped Storage objects,
deletes call-push token rows, and then deletes the Auth user.

Storage cleanup failure, token cleanup failure, or Auth deletion failure
returns a retryable response. The function does not delete the Auth user after
an incomplete cleanup phase. Database cascade cleanup remains dependent on
Postgres foreign keys and must be tested in staging.

## Migration history and staging procedure

Do not rename or delete either duplicate `202612030001` migration. Export and
compare applied migration history for every environment first.

Staging procedure:

1. Confirm the database owner's migration history and backup.
2. Preserve the existing migrations and reconcile names only with the owner.
3. Apply the reconciled forward migration set to staging.
4. Run the complete pgTAP suite; require all 87 assertions to pass.
5. Test RLS and Storage with two authenticated accounts and an anonymous account.
6. Test account deletion and verify Auth, public-data cascades, media objects,
   push tokens, and active-session denial.
7. Test private Realtime typing and call channels, including blocking.
8. Do not apply to production until these checks and the operator sign-offs
   are complete.

## TURN rotation operator procedure

The repository contains:

- `call-turn-credentials` Edge Function credential retrieval.
- Rotation authorization with `TURN_ROTATOR_SECRET`.
- Metered credential creation/cache/lease control.
- A database call-duration cleanup schedule.

It does **not** contain an in-repository TURN credential rotation schedule.
The operator must configure an external scheduler or approved Supabase/pg_cron
procedure that calls:

```text
POST <approved-call-turn-credentials-function-url>
x-turn-rotator-secret: <server-only secret>
{"action":"rotate"}
```

The scheduler interval must keep cache credentials usable for at least one full
call duration plus propagation and safety margins. Validate the result against
the rotation control table and real device call routes. Never copy credentials
or the rotator secret into source or reports.

## Android build gate

The existing signing configuration uses an upload keystore and private key.
The Gradle build must be run with release signing explicitly requested:

```powershell
$env:ORG_GRADLE_PROJECT_vyomReleaseSigning = 'true'
flutter build apk --release --dart-define-from-file=.geoapify.json
flutter build appbundle --release --dart-define-from-file=.geoapify.json
```

If the Play Console identity is not confirmed, label any artifact from this
keystore as a local release-signed test build, not as a Play-approved upload.
Do not create a second production keystore or replace the existing one.

## Remaining release blockers

1. Migration deployment/history reconciliation.
2. pgTAP and disposable staging database verification.
3. Remote RLS/Storage/Realtime verification.
4. Account-deletion staging cascade/session verification.
5. TURN scheduler configuration and real-device call verification.
6. Approved 10 MB reel/photo policy or a separate reel bucket/limit.
7. Play upload identity and signed artifact verification.
8. Android device installation and launch testing.

**Final classification:** Public release remains **BLOCKED**. The codebase is
improved and suitable for further controlled closed-beta/staging work, but
not sufficiently verified for public-store publication.

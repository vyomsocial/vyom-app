# VYOM — Final Release Blockers

## Latest release build result — 2026-12-09 (supersedes the older APK status below)

- `flutter build apk --release --no-pub`: **PASS, exit 0**; Flutter reported `Built build/app/outputs/flutter-apk/app-release.apk (107.0MB)` after 4569.5 seconds.
- Fresh APK: 112,146,328 bytes, timestamp 2026-12-09 14:09 local time. Package `com.connect.vyom`, version `1.0.2` (code 3), min SDK 24, target SDK 36.
- `apksigner verify --verbose --print-certs`: **PASS**, APK Signature Scheme v2; one RSA-2048 signer (`CN=VYOM, OU=Mobile, O=Connect Vyom, L=Jaipur, ST=Rajasthan, C=IN`).
- Local release signing configuration and referenced keystore were present; secret values were not displayed.
- APK SHA-256: `81F1934A0FD2D4C3C8F1A7FC970F00C0512346AE2F70FC84B7CE033CFCD281E9`.
- To fit the 4 GB host, `android/gradle.properties` now limits Gradle heap/metaspace and runs one worker serially. Build emitted non-fatal future-compatibility warnings for Gradle 8.14, AGP 8.11.1 and Kotlin 2.2.20.
- This confirms a local signed APK only. Migration history, staging/remote RLS and Storage, age-assurance/child-safety operations, analyzer, and physical-device/two-device QA remain open. **Production readiness remains NO.**

## Current safety-remediation update — 2026-12-09

1. **Adult-only server gate:** the new migration is source-only. It must be reviewed against the actual database and historical rows, then run through approved staging pgTAP/RLS checks. No production deployment was performed.
2. **Migration ledger conflict:** two historical files use version prefix `202612030001`. Resolve the existing migration-history conflict before attempting to apply a new migration; do not rewrite historical files.
3. **Self-attested DOB only:** no robust age-assurance provider or anti-evasion mechanism is configured. A user-entered DOB is not proof of age.
4. **Age-review/support path missing:** saved ineligible DOB is locked client/server-side, but no actual support contact or correction/appeal workflow is configured.
5. **Child-safety operations missing:** no designated point of contact, published CSAE policy/URL, staffed report queue, content-specific report workflow, escalation/retention procedure, or Play Console Child Safety declaration was verified.
6. **Analyzer:** whole-project analyzer was stopped after 5:01 and targeted analyzer after 3:03 with no diagnostics; neither is a pass.
7. **Remote and devices:** no remote RLS/Storage verification, staging account journey, or two-device QA was run.
8. **Release APK:** `flutter build apk --release --no-pub` remained in AOT/Gradle for 30:13; Ctrl-C exit 1. `flutter build apk --release --no-pub --target-platform=android-arm64` remained there for 19:57; Ctrl-C exit 1. Neither updated `build/app/outputs/flutter-apk/app-release.apk`; it remains the Dec 7 artifact (108,289,267 bytes). No new APK was uploaded or distributed.

**Current disposition: NOT PRODUCTION READY.** See [`VYOM_CHILD_SAFETY_COMPLIANCE_CHECKLIST.md`](./VYOM_CHILD_SAFETY_COMPLIANCE_CHECKLIST.md) and [`VYOM_ADULT_MINOR_ISOLATION_TESTS.md`](./VYOM_ADULT_MINOR_ISOLATION_TESTS.md).

Date: 2026-12-08

## Must close before public release

1. **Database migration and authorization:** the new migration is source-only and unapplied. The checkout has no base DDL for `community_posts`, `messages`, or the authorization helper functions, and local `psql`/Supabase tooling is absent. Verify the expected schema and policies in an authorized staging database, inspect existing visibility/privacy/idempotency-key data, run both pgTAP suites, then obtain approval before any deployment. No remote query or setting change was made here.
2. **Two-account/two-device QA:** no live sender/recipient test was run for Explore, Circle isolation, or chat image/video/PDF delivery, retry, cancellation, expired signed URLs, and unauthorized cross-conversation access.
3. **Static analysis:** current full and targeted analyzer attempts stalled without diagnostics and were interrupted with exit 1. The 163-test full suite passed, but this does not replace analyzer verification.
4. **Chat orphan reclamation:** safe automatic cleanup remains unimplemented. Uploads are deliberately retained after ambiguous or definite send failures; deletion requires a server-side age threshold and a race-safe reference check before removing private objects.
5. **Trusted document inspection:** client-side PDF marker checks are bypassable and do not prove a structurally valid or malware-free PDF. If the product requires that guarantee, add trusted server-side scanning/validation without changing the private bucket model.
6. **Android release bundle:** `flutter build appbundle --release --no-pub` did not yield a recorded completion status. When checked, the build session was no longer available, no Java build process was running, and `build/app/outputs/bundle/release` contained no AAB. Re-run the release build and verify the artifact/signature before release.

## Previously reported release gates

The December 7 release report also lists migration-history reconciliation (`202612030001` duplicate prefix), staging PostgreSQL/pgTAP, Deno Edge Function verification, and two-device QA as unresolved. Those older reports are historical evidence, not re-verification in this pass. Do not infer that the current branch or remote project has passed those gates.

## Read-only staging SQL for the migration preflight

Run only in an authorized SQL console; these queries make no changes and return no credentials:

```sql
-- Counts by semantic state; inspect rows before any reconciliation.
SELECT community_id IS NULL AS community_id_is_null,
       visibility,
       is_private,
       count(*) AS row_count
FROM public.community_posts
GROUP BY 1, 2, 3
ORDER BY 1, 2, 3;

-- Rows that would make the new migration abort.
SELECT id, user_id, community_id, visibility, is_private
FROM public.community_posts
WHERE NOT COALESCE(
  (community_id IS NULL AND visibility = 'public')
  OR (community_id IS NOT NULL AND visibility = 'circle'), false
) OR is_private IS NULL;

-- Existing duplicate client keys, if the column already exists.
SELECT conversation_id, sender_id, client_message_id, count(*) AS row_count
FROM public.messages
WHERE client_message_id IS NOT NULL
GROUP BY conversation_id, sender_id, client_message_id
HAVING count(*) > 1;

-- Inspect actual policies and checks before applying the migration.
SELECT schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_policies
WHERE schemaname = 'public' AND tablename = 'community_posts';

SELECT conname, pg_get_constraintdef(oid), convalidated
FROM pg_constraint
WHERE conrelid = 'public.community_posts'::regclass;
```

If historical rows violate the public/Circle invariant, do not auto-update them. First classify each row from its author-intended audience and Circle membership history, produce an owner-reviewed reconciliation mapping, and rerun the read-only checks before preparing a separate approved data migration.

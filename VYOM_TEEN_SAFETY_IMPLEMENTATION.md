# VYOM Teen-Safety / Adult-Only Implementation Record

**Date:** 2026-12-09  
**Scope:** Adult-only Model A foundation. No teen mode, moderation service, or remote configuration was added.

## Source changes

- Added date-only age calculations and 18th-birthday boundary handling in [`adult_eligibility.dart`](./lib/core/utils/adult_eligibility.dart); invalid, missing, future, and implausibly old dates fail closed.
- Added [`AdultOnlyRouteGate`](./lib/core/widgets/adult_only_route_gate.dart) to authenticated named routes. It routes missing DOB to the age step, prevents under-18 saved DOBs from entering features, and fails closed on profile-load errors. The underage screen explicitly states that an age-review contact path is not configured; no fake support address or workflow is shown.
- Changed signed-in `/welcome` routing to the splash/profile check in [`app_routes.dart`](./lib/core/routes/app_routes.dart).
- Re-checks saved DOB before onboarding resume/skip can route to the main shell in [`onboarding_flow_screen.dart`](./lib/features/onboarding/screens/onboarding_flow_screen.dart). Under-age/ineligible saved DOB is locked in [`step02_age_eligibility_screen.dart`](./lib/features/onboarding/screens/step02_age_eligibility_screen.dart).
- Removed the onboarding-time batch request for location, camera, and microphone. Location collection remains after the adult DOB/profile save sequence.
- Added an unapplied migration [`20261209120000_adult_only_age_gate.sql`](./supabase/migrations/20261209120000_adult_only_age_gate.sql) and authored pgTAP tests in [`adult_only_age_gate.test.sql`](./supabase/tests/adult_only_age_gate.test.sql). The migration refuses to proceed when existing real-user profiles have missing/invalid DOB or a DOB/public-age mismatch; it does not silently rewrite rows.
- Expanded account-report categories for grooming, exploitation, sextortion, and suspected child exploitation in [`report_user_screen.dart`](./lib/features/safety/screens/report_user_screen.dart). This remains a user-report form, not an operational child-safety response system.

## Boundaries and unresolved risks

1. DOB remains self-attested. Client UI plus database consistency checks are not robust age estimation, ID verification, or proof that an account holder is an adult.
2. The date correction/appeal route and designated child-safety contact are absent. An ineligible saved DOB cannot be edited by the client, so affected users can be stranded until a real support process exists.
3. The migration was not executed against local or remote PostgreSQL. Existing production/staging rows, grants, policy composition, RPC dependencies, and migration history have not been verified. Two historical migration files share version prefix `202612030001`; do not deploy until the migration ledger conflict is resolved by the database owner.
4. [`user_reports`](./supabase/migrations/202611280004_trust_reporting_contacts.sql) stores account reports and permits an admin-role read policy, but no staffed queue, case workflow, urgency SLA, evidence preservation, appeals, or escalation integration was verified.
5. There is no verified content-specific post/message report pipeline, child-safety on-call contact, published CSAE standard, or Play Console declaration in this source review.
6. The `private` schema is not configured in a checked-in Supabase config here. Confirm it is excluded from PostgREST's exposed schemas before applying the migration, because authenticated RLS helpers require execution rights.

Google Play's requirements are summarized in [Age-restricted content](https://support.google.com/googleplay/android-developer/answer/16302250?hl=en-GB&rd=1) and [Child Safety Standards](https://support.google.com/googleplay/android-developer/answer/14747720?hl=en-GB). Legal applicability and operational response requirements must be reviewed by qualified counsel and the platform owner.

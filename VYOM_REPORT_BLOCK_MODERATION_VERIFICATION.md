# VYOM Report, Block, and Moderation Verification

**Date:** 2026-12-09  
**Verdict:** Reporting and blocking source paths exist; operational moderation and child-safety response are not verified.

## Report path inspected

- [`ReportUserScreen._submitReport`](./lib/features/safety/screens/report_user_screen.dart) submits the selected account/category/details, optionally calls `DatabaseService.blockUser`, reports partial block failure, and does not claim that a team is reviewing the case.
- Categories now include grooming/inappropriate contact with a minor, exploitation/solicitation, threats, blackmail/sextortion, and suspected child exploitation material.
- [`DatabaseService.submitUserReport`](./lib/core/services/database_service.dart) writes `user_reports`; [`202611280004_trust_reporting_contacts.sql`](./supabase/migrations/202611280004_trust_reporting_contacts.sql) restricts inserts to the reporter and allows reads to JWTs with admin role.
- [`DatabaseService.blockUser`](./lib/core/services/database_service.dart) uses the existing secure user-control RPC. This source-only review does not establish effective remote policies or downstream enforcement.

## Confirmed limitations

- `user_reports` contains `reporter_id`, `reported_user_id`, category, free-text details, status, and timestamp. The checked-in schema does not define report subject type/content ID, attachment/evidence handling, assignment, reviewer notes, resolution, escalation timestamp, or appeal state.
- An admin-select policy is not a staffed queue. No reviewer account, abuse-response SLA, on-call roster, child-safety contact, training record, preservation/retention procedure, or authority-reporting process was available to verify.
- No case status or appeal route is shown to the reporter. No moderator dashboard or evidence-handling workflow was found in this scope.
- Reports for posts/comments/messages may currently route to an account report, so the exact harmful content may not be preserved or identifiable.
- Google Play's Child Safety Standards require published standards, an in-app feedback mechanism, CSAM handling, compliance with applicable child-safety laws, and a designated child-safety point of contact. Source categories and an insert policy alone do not satisfy or prove those requirements: [Google Play Child Safety Standards](https://support.google.com/googleplay/android-developer/answer/14747720?hl=en-GB).

## Actions required before release

- Name an accountable safety owner and publish a monitored child-safety contact; do not use a placeholder address.
- Define and publish CSAE/CSAM policy and response procedures with legal review, including jurisdiction-specific escalation and preservation obligations.
- Add a staffed, access-controlled report queue with content-specific IDs, evidence safeguards, assignment, audit trail, urgency/SLA, resolution and appeal paths.
- Test report submission, block enforcement, admin access, privacy, retention, escalation, and recipient notifications using staging accounts; document actual results.
- Confirm Play Console Child Safety declarations and all in-app/public policy links.

No report or block was sent to an external authority, no remote database was queried or changed, and no production settings were modified.

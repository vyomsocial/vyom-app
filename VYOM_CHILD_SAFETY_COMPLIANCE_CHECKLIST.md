# VYOM Child-Safety Compliance Checklist

**Date:** 2026-12-09  
**Use:** Evidence checklist for the product owner, safety lead, and qualified counsel. It is not a legal opinion or certification.

Google Play policy references: [Age-restricted content and functionality](https://support.google.com/googleplay/android-developer/answer/16302250?hl=en-GB&rd=1) and [Child Safety Standards](https://support.google.com/googleplay/android-developer/answer/14747720?hl=en-GB). India-specific law should be reviewed by qualified counsel; official references include the [POCSO Act](https://www.indiacode.nic.in/indiacode/handle/123456789/2079?view_type=browse) and [MeitY IT Rules](https://www.meity.gov.in/documents/act-and-policies/information-technology-intermediary-guidelines-and-digital-media-ethics-code-rules-2021-it-rules-2021-IjM5QjMtQWa?pageTitle=Information-Technology-%28Intermediary-Guidelines-and-Digital-Media-Ethics-Code%29-Rules%2C-2021).

## Product and audience

- [ ] Owner confirms VYOM's declared Play Store category, target audience, and whether dating/matchmaking is core.
- [ ] Owner/legal approves adult-only Model A; no teen mode is shipped without explicit separate approval.
- [ ] Play Console age-restriction/target-audience declarations are completed and reviewed.
- [x] Local UI route gate uses private DOB and fails closed for missing/ineligible DOB.
- [ ] A stronger age-assurance method is selected and threat-modeled; DOB self-entry is not treated as proof of age.
- [ ] DOB error, age-review, account appeal, deletion, and retention workflows have a real staffed support destination.

## Technical isolation

- [x] New source migration authored with a historical-data preflight; no old rows are silently changed.
- [x] App named-route gate covers authenticated feature routes; signup no longer requests location/camera/microphone before the age step.
- [ ] Migration is reviewed against the live schema and applied only through the authorized deployment process.
- [ ] Duplicate historical migration version `202612030001` is reconciled before attempting migration deployment.
- [ ] Confirm `private` is excluded from PostgREST exposed schemas and grants are least-privilege.
- [ ] Run pgTAP and adversarial RLS tests; include all security-definer RPCs, secondary social tables, realtime, notifications, and Storage paths.
- [ ] Verify effective anonymous/authenticated reads, user-data deletion, logs, backups, and CDN behavior.
- [ ] Complete independent security review of DOB edits, account recovery, OAuth, support/appeal access, and admin/service-role paths.

## Reporting and response operations

- [x] In-app account report includes grooming, exploitation, sextortion, and suspected child-exploitation categories.
- [x] Existing user blocking path remains in place; source path uses the existing secure control RPC.
- [ ] A public child-safety standard/CSAE policy is published at a stable URL and linked in the app.
- [ ] Designated child-safety point of contact is real, staffed, tested, and submitted in Play Console.
- [ ] Content-specific report capture exists for profiles, posts, comments, messages, media, and live interactions.
- [ ] Triage roles, urgent escalation, reviewer audit logs, response SLAs, evidence access/retention, and appeals are implemented and exercised.
- [ ] Applicable legal reporting, preservation, and authority-contact procedures are reviewed and staffed; no source-only claim is treated as legal compliance.
- [ ] Child-safety incident tabletop exercise and account-takeover/report-abuse exercises are completed.

## Verification and release

- [ ] Local analyzer completes with exit 0.
- [ ] SQL/pgTAP authorization suite passes against an isolated supported database; do not use Docker for this task.
- [ ] Remote staging RLS/Storage/policy checks pass with evidence and without production changes.
- [ ] Two-device QA covers adult and blocked/ineligible accounts, reports, blocking, data access, and recovery.
- [ ] Release build is produced from this exact source state, signed as intended, and artifact hash recorded.
- [ ] Product, safety, legal, and release owners sign off independently.

**Current state:** Checklist is incomplete. Do not use it as a declaration of compliance or production readiness.

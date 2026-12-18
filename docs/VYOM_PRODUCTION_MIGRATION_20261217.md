# VYOM Production Migration Sync - 2026-12-17

The Supabase Management API read-only migration-ledger query returned these
six production-applied age-safety migrations:

- `20261217153056_fix_teen_guardian_email_validation_regex`
- `20261217153632_enable_verified_age_matched_teen_social_safeguards`
- `20261217153737_enable_age_eligible_explore_posts_and_community_join`
- `20261217153814_guard_friend_requests_and_preserve_barg_follows`
- `20261217174100_secure_community_poll_and_comment_age_access`
- `20261217175051_prevent_self_verified_guardian_consent`

The SQL in the local files is synchronized against each ledger row's recorded
statements. The production ledger does **not** contain `20261217174200`; the
self-verification protection is recorded as `20261217175051`. Do not create a
`174200` migration based on the timestamp/name supplied outside the ledger.

The unrelated local `20261217153900_guardian_consent_secure_verification.sql`
is not present in the production migration ledger and is excluded from this
production migration mirror. It must not be applied as part of this sync.

No production migrations were applied by this work.

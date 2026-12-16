# VYOM Adult/Minor Isolation Tests

**Date:** 2026-12-09

## Local Dart/Flutter evidence

| Command | Result | What it establishes |
|---|---|---|
| `flutter pub get` | PASS, exit 0 | Dependencies resolved. |
| `dart format` on changed Dart files | PASS, exit 0 | Formatting completed; see final report for final check. |
| `flutter test --no-pub --concurrency=1 test/adult_eligibility_test.dart` | PASS, exit 0; 3 tests | 18th-birthday boundary, missing/future/implausible dates, leap-year boundary. |
| `flutter test --no-pub --concurrency=1 test/batch1_batch2_regression_test.dart` | PASS, exit 0; 7 tests | Authenticated `/welcome` goes through splash; protected feature route is wrapped by adult gate; existing route/auth regressions. |
| `flutter test --no-pub --concurrency=1` | PASS, exit 0; 167 tests | Full serial local Flutter suite, including age gate, route, Explore, and chat-media regressions. |
| `flutter analyze --no-pub` | NOT VERIFIED; interrupted, exit 1 after 5:01 | Only `Analyzing Vyom...` was printed; no diagnostics or completion. Dart analyzer process was still present with about 3.6 seconds CPU time. |
| Targeted `dart analyze` for changed Dart files | NOT VERIFIED; interrupted, exit 1 after 3:03 | File list printed, then no result; analyzer process had about 10 seconds CPU time. |

The test runner had long initial stalls before progress output. The two listed tests did eventually complete successfully. No concurrent Flutter test processes were launched.

## Database test authored, not executed

[`adult_only_age_gate.test.sql`](./supabase/tests/adult_only_age_gate.test.sql) contains 11 pgTAP assertions for:

- private DOB-based adult eligibility and ignoring client age/minor metadata;
- server-derived `profiles.age`;
- restrictive adult RLS policy presence;
- DOB immutability after first save;
- rejection of under-18 DOB and profile details without DOB;
- denial of messaging to an account without adult DOB; and
- fail-closed current-user behavior.

No `psql` or Supabase CLI is installed in the inspected environment. Docker was not used. The SQL test file was not run and is not evidence that RLS works.

### Read-only staging verification SQL

Run only in an authorized staging SQL console after confirming table names. These queries return aggregate counts/policy definitions and make no changes:

```sql
-- Preflight counts mirrored by the migration; do not reconcile automatically.
SELECT
  count(*) FILTER (
    WHERE up.date_of_birth_private IS NULL
  ) AS missing_dob,
  count(*) FILTER (
    WHERE up.date_of_birth_private IS NOT NULL
      AND (
        extract(year FROM age(current_date,
          (up.date_of_birth_private AT TIME ZONE 'UTC')::date)) < 18
        OR extract(year FROM age(current_date,
          (up.date_of_birth_private AT TIME ZONE 'UTC')::date)) > 120
      )
  ) AS invalid_dob,
  count(*) FILTER (
    WHERE up.date_of_birth_private IS NOT NULL
      AND p.age IS DISTINCT FROM extract(year FROM age(current_date,
        (up.date_of_birth_private AT TIME ZONE 'UTC')::date))::integer
  ) AS public_age_mismatch
FROM public.profiles p
LEFT JOIN public.user_profiles up ON up.user_id = p.id
WHERE coalesce(p.profile_type, 'real_user') = 'real_user';

-- Review actual restrictive policies after an approved staging migration.
SELECT tablename, policyname, permissive, roles, cmd, qual, with_check
FROM pg_catalog.pg_policies
WHERE schemaname = 'public'
  AND policyname LIKE '%adult%'
ORDER BY tablename, policyname;

-- Confirm private schema presence and effective grants; separately confirm
-- that the API/PostgREST exposed-schema configuration excludes `private`.
SELECT n.nspname, r.rolname, has_schema_privilege(r.rolname, n.oid, 'USAGE') AS has_usage
FROM pg_catalog.pg_namespace n
CROSS JOIN pg_catalog.pg_roles r
WHERE n.nspname = 'private'
  AND r.rolname IN ('anon', 'authenticated');
```

Do not run migration or data-update SQL from this report. If the preflight counts are nonzero, inspect and obtain an owner-approved reconciliation plan before applying anything.

## Required before calling isolation verified

1. Resolve the duplicate historical migration version prefix `202612030001` without rewriting an applied migration.
2. Run the new migration's read-only preflight and inspect counts/rows in an authorized staging database; reconcile invalid historical data explicitly and obtain owner review.
3. Confirm the target schema/policies/functions exactly match assumptions, `private` is not API-exposed, and all relevant RPCs are adult-gated.
4. Run the pgTAP suite and adversarial tests as adult, missing-DOB, underage, blocked, non-member, and unauthorized users.
5. Verify effective Postgres RLS and Storage policy behavior remotely; source SQL alone is insufficient.
6. Exercise new signup, returning login, OAuth, password recovery, under-18 denial, DOB correction support, Discover/Explore, chat, and reports on two real devices.

**Verdict:** Local age calculation and route-gate tests pass. Database adult/minor isolation is **not verified**.

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000711', 'authenticated', 'authenticated',
   'as-adult@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000712', 'authenticated', 'authenticated',
   'as-teen1@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000713', 'authenticated', 'authenticated',
   'as-teen2@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000714', 'authenticated', 'authenticated',
   'as-unknown@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (
  user_id, display_name, date_of_birth_private, gender,
  age_verification_status, account_eligibility, parental_consent_status, parental_consent_verified_at
)
VALUES
  ('00000000-0000-0000-0000-000000000711', 'Adult User',
   ((CURRENT_DATE - interval '24 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult', 'not_required', NULL),
  ('00000000-0000-0000-0000-000000000712', 'Teen One',
   ((CURRENT_DATE - interval '13 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'teen_safeguarded', 'verified', pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000713', 'Teen Two',
   ((CURRENT_DATE - interval '17 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'teen_safeguarded', 'verified', pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000714', NULL,
   NULL, NULL, 'pending_age_verification', 'pending_age_verification', 'not_required', NULL)
ON CONFLICT (user_id) DO UPDATE
SET date_of_birth_private = EXCLUDED.date_of_birth_private,
    age_verification_status = EXCLUDED.age_verification_status,
    account_eligibility = EXCLUDED.account_eligibility,
    parental_consent_status = EXCLUDED.parental_consent_status,
    parental_consent_verified_at = EXCLUDED.parental_consent_verified_at;

INSERT INTO public.profiles (id, age, is_suspended)
VALUES
  ('00000000-0000-0000-0000-000000000711', 24, false),
  ('00000000-0000-0000-0000-000000000712', 13, false),
  ('00000000-0000-0000-0000-000000000713', 17, false),
  ('00000000-0000-0000-0000-000000000714', NULL, false)
ON CONFLICT (id) DO UPDATE SET is_suspended = EXCLUDED.is_suspended;

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

SELECT extensions.plan(12);

-- 1. Below 13 and future DOB rejected
SELECT extensions.throws_ok(
  $$INSERT INTO public.user_profiles (user_id, date_of_birth_private)
    VALUES ('00000000-0000-0000-0000-000000000714', ((CURRENT_DATE - interval '12 years')::date::timestamp AT TIME ZONE 'UTC'))
    ON CONFLICT (user_id) DO UPDATE SET date_of_birth_private = EXCLUDED.date_of_birth_private$$,
  '22023', NULL, 'DOB below 13 is rejected'
);

SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles
    SET date_of_birth_private = ((CURRENT_DATE + interval '1 day')::date::timestamp AT TIME ZONE 'UTC')
    WHERE user_id = '00000000-0000-0000-0000-000000000714'$$,
  '22023', NULL, 'future DOB is rejected'
);

-- 2. Age 13 & 17 assigned teen_13_17 + teen_mode_enabled=true; Age 18+ assigned adult_18_plus
SELECT extensions.is(
  (SELECT age_tier FROM public.user_profiles WHERE user_id = '00000000-0000-0000-0000-000000000712'),
  'teen_13_17', 'age 13 assigned teen_13_17'
);
SELECT extensions.is(
  (SELECT teen_mode_enabled FROM public.user_profiles WHERE user_id = '00000000-0000-0000-0000-000000000713'),
  true, 'age 17 has teen_mode_enabled=true'
);
SELECT extensions.is(
  (SELECT age_tier FROM public.user_profiles WHERE user_id = '00000000-0000-0000-0000-000000000711'),
  'adult_18_plus', 'adult assigned adult_18_plus'
);

-- 3. Unknown age cannot pass adult or teen eligibility
SELECT extensions.is(
  private.vyom_user_is_adult_v1('00000000-0000-0000-0000-000000000714'),
  false, 'unknown age is not adult'
);
SELECT extensions.is(
  private.vyom_user_is_teen_social_eligible_v1('00000000-0000-0000-0000-000000000714'),
  false, 'unknown age is not teen social eligible'
);

-- 4. Client cannot disable Teen Mode or alter age_tier
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000712', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000712","role":"authenticated"}', true);

SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles SET teen_mode_enabled = false WHERE user_id = '00000000-0000-0000-0000-000000000712'$$,
  '42501', NULL, 'teen cannot disable Teen Mode'
);

-- 5. Verified teen can report same-bracket verified teen, cannot report adult or unknown
SELECT extensions.ok(
  public.report_explore_user('00000000-0000-0000-0000-000000000713', 'Unsafe message', 'harassment') IS NOT NULL,
  'verified teen can report eligible same-bracket teen'
);
SELECT extensions.throws_ok(
  $$SELECT public.report_explore_user('00000000-0000-0000-0000-000000000711', 'Cross bracket', 'harassment')$$,
  '42501', NULL, 'teen cannot report adult target'
);
SELECT extensions.throws_ok(
  $$SELECT public.report_explore_user('00000000-0000-0000-0000-000000000714', 'Unknown target', 'harassment')$$,
  '42501', NULL, 'teen cannot report unknown-age target'
);

-- 6. Teen calling record_swipe is denied
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000711', 'like')$$,
  '42501', NULL, 'teen calling record_swipe is denied'
);

SELECT * FROM extensions.finish();
ROLLBACK;

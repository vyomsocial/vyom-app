BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(8);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000801', 'authenticated',
   'authenticated', 'minor-17@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000802', 'authenticated',
   'authenticated', 'adult-18@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

-- 1. The legacy RPC follows v2 rules and requires a guardian email for teens.
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000801', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000801","role":"authenticated"}', true);

SELECT extensions.throws_ok(
  $$SELECT public.verify_my_adult_dob_v1((CURRENT_DATE - interval '17 years')::date)$$,
  '22023',
  NULL,
  '17-year-old DOB via the legacy RPC requires guardian details'
);

-- 2. Reject 13-year-old DOB.
SELECT extensions.throws_ok(
  $$SELECT public.verify_my_adult_dob_v1((CURRENT_DATE - interval '13 years')::date)$$,
  '42501',
  NULL,
  '13-year-old DOB via the legacy RPC is rejected'
);

-- 3. Reject future DOB.
SELECT extensions.throws_ok(
  $$SELECT public.verify_my_adult_dob_v1((CURRENT_DATE + interval '1 day')::date)$$,
  '22023',
  NULL,
  'Future DOB is rejected'
);

-- 4. Direct insert of underage DOB into user_profiles is rejected.
SELECT extensions.throws_ok(
  $$INSERT INTO public.user_profiles (user_id, date_of_birth_private)
    VALUES ('00000000-0000-0000-0000-000000000801', (CURRENT_DATE - interval '16 years')::timestamp)$$,
  '22023',
  NULL,
  'Direct 16-year-old insert into user_profiles fails'
);

-- 5. Exact 18th birthday is accepted for adult user.
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000802', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000802","role":"authenticated"}', true);

SELECT extensions.is(
  (public.verify_my_adult_dob_v1((CURRENT_DATE - interval '18 years')::date) ->> 'eligible')::boolean,
  true,
  'Exact 18th birthday is eligible'
);

-- 6. User cannot change DOB once set.
SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles
    SET date_of_birth_private = (CURRENT_DATE - interval '25 years')::timestamp
    WHERE user_id = '00000000-0000-0000-0000-000000000802'$$,
  '42501',
  NULL,
  'Locked DOB cannot be edited by user'
);

-- 7. User cannot escalate account_eligibility directly.
SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles
    SET account_eligibility = 'suspended'
    WHERE user_id = '00000000-0000-0000-0000-000000000802'$$,
  '42501',
  NULL,
  'User cannot directly mutate account_eligibility'
);

-- 8. Non-admin cannot call admin_review_age_restriction_v1.
SELECT extensions.throws_ok(
  $$SELECT public.admin_review_age_restriction_v1('00000000-0000-0000-0000-000000000801', 'suspend', 'test')$$,
  '42501',
  NULL,
  'Non-admin cannot call admin_review_age_restriction_v1'
);

SELECT * FROM extensions.finish();
ROLLBACK;

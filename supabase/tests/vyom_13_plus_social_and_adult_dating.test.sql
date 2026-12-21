BEGIN;

SELECT extensions.plan(12);

-- 1. Reject under-13 DOB (12 years old)
INSERT INTO auth.users (id, email) VALUES
  ('10000000-0000-4000-8000-000000000012', 'u12@example.test'),
  ('10000000-0000-4000-8000-000000000013', 'u13@example.test'),
  ('10000000-0000-4000-8000-000000000015', 'u15@example.test'),
  ('10000000-0000-4000-8000-000000000017', 'u17@example.test'),
  ('10000000-0000-4000-8000-000000000018', 'u18@example.test'),
  ('10000000-0000-4000-8000-000000000099', 'u99@example.test')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, first_name, full_name) VALUES
  ('10000000-0000-4000-8000-000000000012', 'Twelve', 'Twelve User'),
  ('10000000-0000-4000-8000-000000000013', 'Thirteen', 'Thirteen User'),
  ('10000000-0000-4000-8000-000000000015', 'Fifteen', 'Fifteen User'),
  ('10000000-0000-4000-8000-000000000017', 'Seventeen', 'Seventeen User'),
  ('10000000-0000-4000-8000-000000000018', 'Eighteen', 'Eighteen User'),
  ('10000000-0000-4000-8000-000000000099', 'Unknown', 'Unknown User')
ON CONFLICT (id) DO NOTHING;

SET LOCAL ROLE authenticated;

SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000012', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000012","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.verify_my_dob_v2((CURRENT_DATE - interval '12 years')::date, 'parent12@example.test')$$,
  '42501',
  NULL,
  '12-year-old signup is rejected by verify_my_dob_v2'
);

-- 2-4. 13, 15, 17 year olds enter Teen Mode (teen_13_17)
SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000013', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000013","role":"authenticated"}', true);
SELECT extensions.is(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '13 years')::date, 'parent13@example.test') ->> 'age_tier'),
  'teen_13_17',
  '13-year-old assigned teen_13_17'
);

SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000015', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000015","role":"authenticated"}', true);
SELECT extensions.is(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '15 years')::date, 'parent15@example.test') ->> 'age_tier'),
  'teen_13_17',
  '15-year-old assigned teen_13_17'
);

SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000017', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000017","role":"authenticated"}', true);
SELECT extensions.is(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '17 years')::date, 'parent17@example.test') ->> 'teen_mode')::boolean,
  true,
  '17-year-old has teen_mode=true'
);

-- 5. 18+ adult eligibility
SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000018', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000018","role":"authenticated"}', true);
SELECT extensions.is(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '18 years')::date, NULL) ->> 'age_tier'),
  'adult_18_plus',
  '18-year-old assigned adult_18_plus'
);

-- 6. Teen cannot bypass into Swipe RPC
SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000015', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000015","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('10000000-0000-4000-8000-000000000018'::uuid, 'like')$$,
  '42501',
  NULL,
  'Teen cannot call record_swipe directly'
);

-- 7. Teen cannot tamper with DOB or teen_mode_enabled
SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles SET teen_mode_enabled = false WHERE user_id = '10000000-0000-4000-8000-000000000015'::uuid$$,
  '42501',
  NULL,
  'Teen cannot disable teen_mode_enabled via direct update'
);

SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles SET date_of_birth_private = (CURRENT_DATE - interval '20 years') WHERE user_id = '10000000-0000-4000-8000-000000000015'::uuid$$,
  '42501',
  NULL,
  'Teen cannot modify locked DOB directly'
);

-- 8. Adult-to-teen messaging is blocked
SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000018', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000018","role":"authenticated"}', true);
SELECT extensions.is(
  public.vyom_can_message_user_v1('10000000-0000-4000-8000-000000000015'::uuid),
  false,
  'Adult cannot message teen account'
);

-- 9. Unknown-age user fails closed for adult dating & messaging
SELECT pg_catalog.set_config('request.jwt.claim.sub', '10000000-0000-4000-8000-000000000099', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"10000000-0000-4000-8000-000000000099","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('10000000-0000-4000-8000-000000000018'::uuid, 'like')$$,
  '42501',
  NULL,
  'Unknown-age user cannot call record_swipe'
);

-- 10-11. Play billing & adult-only helper checks (service role)
RESET ROLE;
SELECT extensions.is(
  private.vyom_user_is_adult_v1('10000000-0000-4000-8000-000000000015'::uuid),
  false,
  'Teen fails vyom_user_is_adult_v1'
);
SELECT extensions.is(
  private.vyom_user_is_adult_v1('10000000-0000-4000-8000-000000000018'::uuid),
  true,
  'Verified 18+ passes vyom_user_is_adult_v1'
);

SELECT * FROM extensions.finish();
ROLLBACK;

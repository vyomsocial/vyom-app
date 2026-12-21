BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000811', 'authenticated', 'authenticated',
   'rs-adult-a@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000812', 'authenticated', 'authenticated',
   'rs-adult-b@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000813', 'authenticated', 'authenticated',
   'rs-adult-c@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000814', 'authenticated', 'authenticated',
   'rs-teen@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000815', 'authenticated', 'authenticated',
   'rs-under18@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000816', 'authenticated', 'authenticated',
   'rs-nodob@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000817', 'authenticated', 'authenticated',
   'rs-suspended@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000818', 'authenticated', 'authenticated',
   'rs-incognito@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000819', 'authenticated', 'authenticated',
   'rs-blocked@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (
  user_id, display_name, date_of_birth_private, gender,
  age_verification_status, account_eligibility
)
VALUES
  ('00000000-0000-0000-0000-000000000811', 'Adult A',
   ((CURRENT_DATE - interval '25 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult'),
  ('00000000-0000-0000-0000-000000000812', 'Adult B',
   ((CURRENT_DATE - interval '27 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'eligible_adult'),
  ('00000000-0000-0000-0000-000000000813', 'Adult C',
   ((CURRENT_DATE - interval '29 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult'),
  ('00000000-0000-0000-0000-000000000814', 'Teen User',
   ((CURRENT_DATE - interval '16 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_restricted', 'restricted_minor'),
  ('00000000-0000-0000-0000-000000000815', 'Under18 User',
   ((CURRENT_DATE - interval '17 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'pending_age_verification', 'pending_age_verification'),
  ('00000000-0000-0000-0000-000000000816', NULL,
   NULL,
   NULL, 'pending_age_verification', 'pending_age_verification'),
  ('00000000-0000-0000-0000-000000000817', 'Suspended Adult',
   ((CURRENT_DATE - interval '30 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'eligible_adult'),
  ('00000000-0000-0000-0000-000000000818', 'Incognito Adult',
   ((CURRENT_DATE - interval '28 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult'),
  ('00000000-0000-0000-0000-000000000819', 'Blocked Adult',
   ((CURRENT_DATE - interval '26 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'eligible_adult')
ON CONFLICT (user_id) DO UPDATE
SET display_name = EXCLUDED.display_name,
    date_of_birth_private = EXCLUDED.date_of_birth_private,
    age_verification_status = EXCLUDED.age_verification_status,
    account_eligibility = EXCLUDED.account_eligibility;

INSERT INTO public.profiles (id, age, is_private, is_incognito, is_suspended)
VALUES
  ('00000000-0000-0000-0000-000000000811', 25, false, false, false),
  ('00000000-0000-0000-0000-000000000812', 27, false, false, false),
  ('00000000-0000-0000-0000-000000000813', 29, false, false, false),
  ('00000000-0000-0000-0000-000000000814', 16, false, false, false),
  ('00000000-0000-0000-0000-000000000815', 17, false, false, false),
  ('00000000-0000-0000-0000-000000000816', 25, false, false, false),
  ('00000000-0000-0000-0000-000000000817', 30, false, false, true),
  ('00000000-0000-0000-0000-000000000818', 28, false, true, false),
  ('00000000-0000-0000-0000-000000000819', 26, false, false, false)
ON CONFLICT (id) DO UPDATE
SET age = EXCLUDED.age,
    is_private = EXCLUDED.is_private,
    is_incognito = EXCLUDED.is_incognito,
    is_suspended = EXCLUDED.is_suspended;

INSERT INTO public.profile_visibility (user_id, profile_visibility, discoverability)
SELECT id, 'public', 'everyone'
FROM public.profiles
WHERE id::text LIKE '00000000-0000-0000-0000-00000000081_'
ON CONFLICT (user_id) DO UPDATE
SET profile_visibility = EXCLUDED.profile_visibility,
    discoverability = EXCLUDED.discoverability;

INSERT INTO public.explore_user_controls (user_id, target_user_id, control)
VALUES (
  '00000000-0000-0000-0000-000000000811',
  '00000000-0000-0000-0000-000000000819',
  'block'
)
ON CONFLICT DO NOTHING;

SELECT extensions.plan(18);

-- 1. Adult A likes Adult B (one-way like)
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000811', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000811","role":"authenticated"}', true);

SELECT extensions.is(
  (public.record_swipe('00000000-0000-0000-0000-000000000812', 'like')->>'matched')::boolean,
  false,
  'one-way adult like does not match'
);

-- 2. Repeated Like is idempotent
SELECT extensions.is(
  (public.record_swipe('00000000-0000-0000-0000-000000000812', 'like')->>'duplicate')::boolean,
  true,
  'repeated identical like returns duplicate=true'
);

-- 3. Adult A passes Adult C, repeated pass is idempotent
SELECT extensions.is(
  public.record_swipe('00000000-0000-0000-0000-000000000813', 'pass')->>'action',
  'pass',
  'adult pass succeeds'
);
SELECT extensions.is(
  (public.record_swipe('00000000-0000-0000-0000-000000000813', 'pass')->>'duplicate')::boolean,
  true,
  'repeated pass returns duplicate=true'
);

-- 4. Adult A cannot swipe teen, blocked, suspended, or incognito profiles
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000814', 'like')$$,
  'P0002', NULL, 'adult cannot swipe teen profile'
);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000819', 'like')$$,
  '42501', NULL, 'blocked profile is rejected'
);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000817', 'like')$$,
  'P0002', NULL, 'suspended profile is rejected'
);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000818', 'like')$$,
  'P0002', NULL, 'incognito profile is rejected'
);

-- 5. Direct table insert into public.swipes is blocked
SELECT extensions.throws_ok(
  $$INSERT INTO public.swipes (user_id, target_id, action) VALUES ('00000000-0000-0000-0000-000000000811', '00000000-0000-0000-0000-000000000812', 'like')$$,
  '42501', NULL, 'direct client insert into public.swipes is rejected'
);

-- 6. Teen, under-18, and missing/unverified DOB cannot swipe
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000814', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000814","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000811', 'like')$$,
  '42501', NULL, 'teen cannot swipe'
);

SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000815', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000815","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000811', 'like')$$,
  '42501', NULL, 'under-18 unverified user cannot swipe'
);

SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000816', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000816","role":"authenticated"}', true);
SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('00000000-0000-0000-0000-000000000811', 'like')$$,
  '42501', NULL, 'missing DOB user cannot swipe'
);

-- 7. Adult B super-likes Adult A -> mutual match + single conversation + notifications
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000812', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000812","role":"authenticated"}', true);

SELECT extensions.is(
  (public.record_swipe('00000000-0000-0000-0000-000000000811', 'super_like')->>'matched')::boolean,
  true,
  'mutual like/super_like creates match'
);

SELECT extensions.is(
  (public.record_swipe('00000000-0000-0000-0000-000000000811', 'super_like')->>'duplicate')::boolean,
  true,
  'repeated mutual super_like returns duplicate=true without duplicating match'
);

RESET ROLE;

SELECT extensions.is(
  (SELECT pg_catalog.count(*)::integer FROM public.conversations c
   WHERE c.participant_a = '00000000-0000-0000-0000-000000000811'
     AND c.participant_b = '00000000-0000-0000-0000-000000000812'),
  1,
  'mutual match creates exactly one conversation'
);

SELECT extensions.is(
  (SELECT pg_catalog.count(*)::integer FROM public.user_notifications n
   WHERE n.user_id = '00000000-0000-0000-0000-000000000812'
     AND n.actor_id = '00000000-0000-0000-0000-000000000811'
     AND n.event_type = 'profile_like'),
  1,
  'like notification is delivered once to recipient'
);

SELECT extensions.is(
  (SELECT pg_catalog.count(*)::integer FROM public.user_notifications n
   WHERE n.event_type = 'match_created'
     AND (
       (n.user_id = '00000000-0000-0000-0000-000000000811' AND n.actor_id = '00000000-0000-0000-0000-000000000812')
       OR (n.user_id = '00000000-0000-0000-0000-000000000812' AND n.actor_id = '00000000-0000-0000-0000-000000000811')
     )),
  2,
  'match notification is delivered once to each participant'
);

SELECT extensions.ok(
  (SELECT bool_and(
     n.entity_id = (
       SELECT c.id FROM public.conversations c
       WHERE c.participant_a = '00000000-0000-0000-0000-000000000811'
         AND c.participant_b = '00000000-0000-0000-0000-000000000812'
       LIMIT 1
     )
   )
   FROM public.user_notifications n
   WHERE n.event_type = 'match_created'
     AND n.user_id IN ('00000000-0000-0000-0000-000000000811', '00000000-0000-0000-0000-000000000812')),
  'match notifications point to the exact match conversation'
);

SELECT * FROM extensions.finish();
ROLLBACK;

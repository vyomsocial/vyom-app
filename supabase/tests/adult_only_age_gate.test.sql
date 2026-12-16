BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000801', 'authenticated', 'authenticated',
   'adult-gate-a@example.invalid', '', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000802', 'authenticated', 'authenticated',
   'adult-gate-no-dob@example.invalid', '', now(), '{}'::jsonb,
   '{"is_minor":false,"age":99}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000803', 'authenticated', 'authenticated',
   'adult-gate-underage@example.invalid', '', now(), '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth_private)
VALUES (
  '00000000-0000-0000-0000-000000000801',
  ((CURRENT_DATE - INTERVAL '30 years')::date::timestamp AT TIME ZONE 'UTC')
)
ON CONFLICT (user_id) DO UPDATE
SET date_of_birth_private = EXCLUDED.date_of_birth_private;

INSERT INTO public.user_profiles (user_id)
VALUES ('00000000-0000-0000-0000-000000000802')
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO public.profiles (id, age, is_private)
VALUES (
  '00000000-0000-0000-0000-000000000801',
  18,
  false
)
ON CONFLICT (id) DO UPDATE
SET age = EXCLUDED.age, is_private = EXCLUDED.is_private;

SELECT extensions.plan(11);

SELECT extensions.ok(
  private.vyom_user_is_adult_v1('00000000-0000-0000-0000-000000000801'),
  'trusted DOB classifies the adult fixture as eligible'
);

SELECT extensions.is(
  private.vyom_user_is_adult_v1('00000000-0000-0000-0000-000000000802'),
  false,
  'client-supplied age and minor flags do not establish eligibility'
);

SELECT extensions.is(
  (SELECT age FROM public.profiles
   WHERE id = '00000000-0000-0000-0000-000000000801'),
  30,
  'server trigger replaces a spoofed public age with DOB-derived age'
);

SELECT extensions.is(
  (SELECT count(*)::integer
   FROM pg_catalog.pg_policies
   WHERE schemaname = 'public'
     AND tablename = 'profiles'
     AND policyname = 'profiles_adult_actor_guard_v1'
     AND permissive = 'RESTRICTIVE'),
  1,
  'profiles has an adult-only restrictive RLS guard'
);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000801',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000801","role":"authenticated"}',
  true
);

SELECT extensions.ok(
  private.vyom_current_user_is_adult_v1(),
  'authenticated adult passes the current-user server guard'
);

SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles
    SET date_of_birth_private = date_of_birth_private - INTERVAL '1 year'
    WHERE user_id = '00000000-0000-0000-0000-000000000801'$$,
  '42501',
  NULL,
  'a user cannot alter an established DOB to change eligibility'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000803',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000803","role":"authenticated"}',
  true
);
SELECT extensions.throws_ok(
  $$INSERT INTO public.user_profiles (user_id, date_of_birth_private)
    VALUES (
      '00000000-0000-0000-0000-000000000803',
      ((CURRENT_DATE - INTERVAL '17 years')::date::timestamp AT TIME ZONE 'UTC')
    )$$,
  '22023',
  NULL,
  'under-18 DOB is rejected by the server-side trigger'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000802',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000802","role":"authenticated"}',
  true
);
SELECT extensions.throws_ok(
  $$UPDATE public.user_profiles
    SET display_name = 'Must not save without DOB'
    WHERE user_id = '00000000-0000-0000-0000-000000000802'$$,
  '42501',
  NULL,
  'profile details cannot be saved when the private DOB is missing'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.profiles (id, age)
    VALUES ('00000000-0000-0000-0000-000000000802', 99)$$,
  '42501',
  NULL,
  'a profile without an adult DOB cannot be created from client age claims'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000801',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000801","role":"authenticated"}',
  true
);
SELECT extensions.is(
  public.vyom_can_message_user_v1('00000000-0000-0000-0000-000000000802'),
  false,
  'messages cannot target a user without an adult DOB'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000802',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000802","role":"authenticated"}',
  true
);

SELECT extensions.is(
  private.vyom_current_user_is_adult_v1(),
  false,
  'an account without a private DOB fails closed despite forged client metadata'
);

RESET ROLE;
SELECT * FROM extensions.finish();
ROLLBACK;

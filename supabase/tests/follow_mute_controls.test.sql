BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

INSERT INTO auth.users (
  id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000001101', 'authenticated',
    'authenticated', 'follow-controls-a@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000001102', 'authenticated',
    'authenticated', 'follow-controls-b@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000001103', 'authenticated',
    'authenticated', 'follow-controls-missing-profile@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth_private)
VALUES
  ('00000000-0000-0000-0000-000000001101', '2000-01-01T00:00:00Z'),
  ('00000000-0000-0000-0000-000000001102', '2000-01-01T00:00:00Z'),
  ('00000000-0000-0000-0000-000000001103', '2000-01-01T00:00:00Z')
ON CONFLICT (user_id) DO UPDATE
SET date_of_birth_private = EXCLUDED.date_of_birth_private;

INSERT INTO public.profiles (id, is_private, is_suspended)
VALUES
  ('00000000-0000-0000-0000-000000001101', false, false),
  ('00000000-0000-0000-0000-000000001102', false, false)
ON CONFLICT (id) DO UPDATE
SET is_private = EXCLUDED.is_private,
    is_suspended = EXCLUDED.is_suspended;

SELECT extensions.plan(8);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000001101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000001101","role":"authenticated"}',
  true
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      auth.uid(),
      '00000000-0000-0000-0000-000000001102'
    )$$,
  'a user can follow an existing public profile with INSERT only'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.user_follows
    WHERE follower_id = auth.uid()
      AND target_id = '00000000-0000-0000-0000-000000001102'
  ),
  1,
  'the follow is persisted exactly once'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      auth.uid(),
      '00000000-0000-0000-0000-000000001102'
    )
    ON CONFLICT (follower_id, target_id)
    DO UPDATE SET created_at = EXCLUDED.created_at$$,
  '42501',
  NULL,
  'merge-style upsert is blocked when UPDATE permission is revoked'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      auth.uid(),
      '00000000-0000-0000-0000-000000001103'
    )$$,
  '42501',
  NULL,
  'a UUID without a profile cannot be followed'
);

SELECT extensions.is(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000001102'::uuid,
    'mute',
    true
  ),
  true,
  'muting an existing user succeeds'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.fetch_muted_profiles_v1()
    WHERE id = '00000000-0000-0000-0000-000000001102'
  ),
  1,
  'muted account listing is scoped to the signed-in user'
);

SELECT extensions.is(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000001102'::uuid,
    'mute',
    false
  ),
  true,
  'unmuting an account succeeds'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.fetch_muted_profiles_v1()
    WHERE id = '00000000-0000-0000-0000-000000001102'
  ),
  0,
  'unmuted account is removed from the muted list'
);

SELECT * FROM extensions.finish();
ROLLBACK;

BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(7);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000901', 'authenticated',
   'authenticated', 'vyom-user@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000902', 'authenticated',
   'authenticated', 'barg-origin-user@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, first_name, full_name, age, is_private, is_suspended, is_incognito, profile_type)
VALUES
  ('00000000-0000-0000-0000-000000000901', 'VyomUser', 'Vyom User', 28, false, false, false, 'real_user')
ON CONFLICT (id) DO UPDATE SET
  first_name = EXCLUDED.first_name,
  is_private = false,
  is_suspended = false,
  is_incognito = false;

INSERT INTO public.barg_profiles (
  barg_id, barg_username, barg_full_name, barg_biography, barg_is_verified, barg_created_at, barg_updated_at
)
VALUES (
  '00000000-0000-0000-0000-000000000902',
  'legacy_barg_star',
  'Legacy Barg Star',
  'Original BARG bio',
  true,
  now(),
  now()
)
ON CONFLICT (barg_id) DO NOTHING;

-- Simulate unified profile creation for the legacy BARG user.
INSERT INTO public.profiles (
  id, first_name, full_name, bio, is_verified, is_suspended, is_incognito, is_private,
  profile_type, barg_username, barg_full_name, barg_biography
)
VALUES (
  '00000000-0000-0000-0000-000000000902',
  'Legacy Barg Star',
  'Legacy Barg Star',
  'Original BARG bio',
  true,
  false,
  false,
  false,
  'real_user',
  'legacy_barg_star',
  'Legacy Barg Star',
  'Original BARG bio'
)
ON CONFLICT (id) DO UPDATE SET
  barg_username = EXCLUDED.barg_username,
  is_suspended = false,
  is_incognito = false,
  is_private = false;

-- Bidirectional follow: VYOM user follows BARG-origin user, BARG-origin user follows VYOM user.
INSERT INTO public.user_follows (follower_id, target_id)
VALUES
  ('00000000-0000-0000-0000-000000000901', '00000000-0000-0000-0000-000000000902'),
  ('00000000-0000-0000-0000-000000000902', '00000000-0000-0000-0000-000000000901')
ON CONFLICT (follower_id, target_id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000901', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000901","role":"authenticated"}', true);

SELECT extensions.is(
  (SELECT followers FROM public.get_follow_stats_v1('00000000-0000-0000-0000-000000000902')),
  1::bigint,
  'BARG-origin user followers count includes VYOM follower'
);

SELECT extensions.is(
  (SELECT following FROM public.get_follow_stats_v1('00000000-0000-0000-0000-000000000902')),
  1::bigint,
  'BARG-origin user following count includes VYOM following'
);

SELECT extensions.is(
  (SELECT count(*) FROM public.get_follow_profiles_v1('00000000-0000-0000-0000-000000000902', 'followers')),
  1::bigint,
  'get_follow_profiles_v1 returns VYOM follower of BARG-origin user'
);

SELECT extensions.is(
  (SELECT count(*) FROM public.get_follow_profiles_v1('00000000-0000-0000-0000-000000000901', 'following')),
  1::bigint,
  'get_follow_profiles_v1 returns BARG-origin user in VYOM user following list'
);

-- Unfollow check
RESET ROLE;
DELETE FROM public.user_follows
WHERE follower_id = '00000000-0000-0000-0000-000000000902'
  AND target_id = '00000000-0000-0000-0000-000000000901';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000901', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000901","role":"authenticated"}', true);

SELECT extensions.is(
  (SELECT following FROM public.get_follow_stats_v1('00000000-0000-0000-0000-000000000902')),
  0::bigint,
  'unfollowing decrements BARG-origin user following count'
);

-- Block check hides user from get_follow_profiles_v1
RESET ROLE;
INSERT INTO public.explore_user_controls (user_id, target_user_id, control)
VALUES ('00000000-0000-0000-0000-000000000901', '00000000-0000-0000-0000-000000000902', 'block')
ON CONFLICT DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000901', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000901","role":"authenticated"}', true);

SELECT extensions.is(
  (SELECT count(*) FROM public.get_follow_profiles_v1('00000000-0000-0000-0000-000000000901', 'following')),
  0::bigint,
  'get_follow_profiles_v1 excludes blocked users'
);

SELECT extensions.is(
  (SELECT count(*) FROM public.get_follow_profiles_v1('00000000-0000-0000-0000-000000000902', 'followers')),
  0::bigint,
  'get_follow_profiles_v1 blocks viewing blocked user follow list'
);

SELECT * FROM extensions.finish();
ROLLBACK;

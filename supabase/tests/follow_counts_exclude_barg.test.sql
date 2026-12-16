BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(3);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000701', 'authenticated',
   'authenticated', 'follow-count-owner@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000702', 'authenticated',
   'authenticated', 'follow-count-target@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000703', 'authenticated',
   'authenticated', 'follow-count-follower@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth_private)
VALUES
  ('00000000-0000-0000-0000-000000000701',
   ((current_date - interval '30 years')::date::timestamp at time zone 'UTC')),
  ('00000000-0000-0000-0000-000000000702',
   ((current_date - interval '29 years')::date::timestamp at time zone 'UTC')),
  ('00000000-0000-0000-0000-000000000703',
   ((current_date - interval '28 years')::date::timestamp at time zone 'UTC'))
ON CONFLICT (user_id) DO UPDATE SET
  date_of_birth_private = EXCLUDED.date_of_birth_private;

INSERT INTO public.profiles (id, first_name, age, is_private, is_suspended, is_incognito)
VALUES
  ('00000000-0000-0000-0000-000000000701', 'FollowOwner', 30, false, false, false),
  ('00000000-0000-0000-0000-000000000702', 'FollowTarget', 29, false, false, false),
  ('00000000-0000-0000-0000-000000000703', 'FollowFollower', 28, false, false, false)
ON CONFLICT (id) DO UPDATE SET
  first_name = EXCLUDED.first_name,
  is_private = false,
  is_suspended = false,
  is_incognito = false;

INSERT INTO public.user_follows (follower_id, target_id)
VALUES
  ('00000000-0000-0000-0000-000000000701',
   '00000000-0000-0000-0000-000000000702'),
  ('00000000-0000-0000-0000-000000000703',
   '00000000-0000-0000-0000-000000000701')
ON CONFLICT (follower_id, target_id) DO NOTHING;

ALTER TABLE public.user_follows
  DROP CONSTRAINT user_follows_target_must_be_vyom_user_uuid_v1;
INSERT INTO public.user_follows (follower_id, target_id)
VALUES ('00000000-0000-0000-0000-000000000701', 'barg_legacy_creator')
ON CONFLICT (follower_id, target_id) DO NOTHING;
ALTER TABLE public.user_follows
  ADD CONSTRAINT user_follows_target_must_be_vyom_user_uuid_v1
  CHECK (
    target_id ~*
    '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
  ) NOT VALID;

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000701',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000701","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (SELECT followers
   FROM public.get_follow_stats_v1('00000000-0000-0000-0000-000000000701')),
  1::bigint,
  'followers counts include the real VYOM follower'
);

SELECT extensions.is(
  (SELECT following
   FROM public.get_follow_stats_v1('00000000-0000-0000-0000-000000000701')),
  1::bigint,
  'following counts exclude legacy BARG creator rows'
);

RESET ROLE;
SELECT extensions.throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      '00000000-0000-0000-0000-000000000701',
      'barg_new_creator'
    )$$,
  '23514',
  NULL,
  'new BARG follow rows are rejected by the database'
);

SELECT * FROM extensions.finish();
ROLLBACK;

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
  ('00000000-0000-0000-0000-000000000801', 'authenticated',
    'authenticated', 'connection-a@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000802', 'authenticated',
    'authenticated', 'connection-b@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, is_private)
VALUES
  ('00000000-0000-0000-0000-000000000801', false),
  ('00000000-0000-0000-0000-000000000802', false)
ON CONFLICT (id) DO UPDATE SET is_private = EXCLUDED.is_private;

INSERT INTO public.friend_requests (requester_id, recipient_id, status)
VALUES (
  '00000000-0000-0000-0000-000000000802',
  '00000000-0000-0000-0000-000000000801',
  'accepted'
)
ON CONFLICT (requester_id, recipient_id)
DO UPDATE SET status = EXCLUDED.status;

INSERT INTO public.user_follows (follower_id, target_id)
VALUES
  ('00000000-0000-0000-0000-000000000801',
   '00000000-0000-0000-0000-000000000802'),
  ('00000000-0000-0000-0000-000000000802',
   '00000000-0000-0000-0000-000000000801')
ON CONFLICT DO NOTHING;

SELECT extensions.plan(8);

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

SELECT extensions.is(
  public.remove_connection_v1('00000000-0000-0000-0000-000000000802'::uuid),
  true,
  'a connected user can remove an accepted connection'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.friend_requests
    WHERE status = 'accepted'
      AND (
        (requester_id = auth.uid()
         AND recipient_id = '00000000-0000-0000-0000-000000000802')
        OR
        (requester_id = '00000000-0000-0000-0000-000000000802'
         AND recipient_id = auth.uid())
      )
  ),
  0,
  'removing a connection deletes accepted requests in either direction'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.user_follows
    WHERE (follower_id = auth.uid()
           AND target_id = '00000000-0000-0000-0000-000000000802')
       OR (follower_id = '00000000-0000-0000-0000-000000000802'
           AND target_id = auth.uid()::text)
  ),
  0,
  'removing a connection deletes both follow directions'
);

RESET ROLE;

INSERT INTO public.friend_requests (requester_id, recipient_id, status)
VALUES (
  '00000000-0000-0000-0000-000000000801',
  '00000000-0000-0000-0000-000000000802',
  'accepted'
)
ON CONFLICT (requester_id, recipient_id)
DO UPDATE SET status = EXCLUDED.status;

INSERT INTO public.user_follows (follower_id, target_id)
VALUES
  ('00000000-0000-0000-0000-000000000801',
   '00000000-0000-0000-0000-000000000802'),
  ('00000000-0000-0000-0000-000000000802',
   '00000000-0000-0000-0000-000000000801')
ON CONFLICT DO NOTHING;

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

SELECT extensions.is(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000000802'::uuid,
    'block',
    true
  ),
  true,
  'blocking a user succeeds'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.friend_requests
    WHERE (requester_id = auth.uid()
           AND recipient_id = '00000000-0000-0000-0000-000000000802')
       OR (requester_id = '00000000-0000-0000-0000-000000000802'
           AND recipient_id = auth.uid())
  ),
  0,
  'blocking removes pending and accepted connection requests'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.user_follows
    WHERE (follower_id = auth.uid()
           AND target_id = '00000000-0000-0000-0000-000000000802')
       OR (follower_id = '00000000-0000-0000-0000-000000000802'
           AND target_id = auth.uid()::text)
  ),
  0,
  'blocking removes both follow directions'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.fetch_blocked_profiles_v1()
    WHERE id = '00000000-0000-0000-0000-000000000802'
  ),
  1,
  'blocked profile listing is scoped to the signed-in user'
);

SELECT extensions.is(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000000802'::uuid,
    'block',
    false
  ),
  true,
  'the blocked user can be unblocked'
);

SELECT * FROM extensions.finish();
ROLLBACK;

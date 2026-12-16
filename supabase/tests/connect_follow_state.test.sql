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
  ('00000000-0000-0000-0000-000000000901', 'authenticated',
    'authenticated', 'connect-state-a@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000902', 'authenticated',
    'authenticated', 'connect-state-b@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000903', 'authenticated',
    'authenticated', 'connect-state-c@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000904', 'authenticated',
    'authenticated', 'connect-state-d@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000905', 'authenticated',
    'authenticated', 'connect-state-e@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, is_private)
VALUES
  ('00000000-0000-0000-0000-000000000901', false),
  ('00000000-0000-0000-0000-000000000902', false),
  ('00000000-0000-0000-0000-000000000903', true),
  ('00000000-0000-0000-0000-000000000904', true),
  ('00000000-0000-0000-0000-000000000905', true)
ON CONFLICT (id) DO UPDATE SET is_private = EXCLUDED.is_private;

INSERT INTO public.friend_requests (requester_id, recipient_id, status)
VALUES
  ('00000000-0000-0000-0000-000000000901',
   '00000000-0000-0000-0000-000000000903', 'pending'),
  ('00000000-0000-0000-0000-000000000904',
   '00000000-0000-0000-0000-000000000901', 'pending'),
  ('00000000-0000-0000-0000-000000000905',
   '00000000-0000-0000-0000-000000000901', 'accepted')
ON CONFLICT (requester_id, recipient_id)
DO UPDATE SET status = EXCLUDED.status;

SELECT extensions.plan(5);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000901',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000901","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (
    public.get_profile_access_status_v1(
      '00000000-0000-0000-0000-000000000902'
    ) ->> 'is_connected'
  )::boolean,
  false,
  'a public profile is accessible but is not falsely marked connected'
);

SELECT extensions.is(
  public.get_profile_access_status_v1(
    '00000000-0000-0000-0000-000000000903'
  ) ->> 'request_direction',
  'outgoing',
  'outgoing private connect requests are distinguished'
);

SELECT extensions.is(
  public.get_profile_access_status_v1(
    '00000000-0000-0000-0000-000000000904'
  ) ->> 'request_direction',
  'incoming',
  'incoming private connect requests are distinguished'
);

SELECT extensions.is(
  (
    public.get_profile_access_status_v1(
      '00000000-0000-0000-0000-000000000905'
    ) ->> 'is_connected'
  )::boolean,
  true,
  'an accepted request is reported as a connection'
);

SELECT extensions.is(
  (
    public.get_profile_access_status_v1(
      '00000000-0000-0000-0000-000000000901'
    ) ->> 'request_status'
  ),
  'accepted',
  'the signed-in user profile reports its self state consistently'
);

SELECT * FROM extensions.finish();
ROLLBACK;

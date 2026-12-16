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
  ('00000000-0000-0000-0000-000000001001', 'authenticated',
    'authenticated', 'chat-cleanup-a@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000001002', 'authenticated',
    'authenticated', 'chat-cleanup-b@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now()),
  ('00000000-0000-0000-0000-000000001003', 'authenticated',
    'authenticated', 'chat-cleanup-c@example.invalid', '',
    pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(),
    pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, is_private)
VALUES
  ('00000000-0000-0000-0000-000000001001', false),
  ('00000000-0000-0000-0000-000000001002', false),
  ('00000000-0000-0000-0000-000000001003', false)
ON CONFLICT (id) DO UPDATE SET is_private = EXCLUDED.is_private;

INSERT INTO public.conversations (id, participant_a, participant_b)
VALUES
  (
    '00000000-0000-0000-0000-000000001101',
    '00000000-0000-0000-0000-000000001001',
    '00000000-0000-0000-0000-000000001002'
  ),
  (
    '00000000-0000-0000-0000-000000001102',
    '00000000-0000-0000-0000-000000001001',
    '00000000-0000-0000-0000-000000001003'
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.media_assets (
  id,
  owner_id,
  purpose,
  object_key,
  content_type,
  byte_size,
  idempotency_key,
  status
)
VALUES (
  '00000000-0000-0000-0000-000000001201',
  '00000000-0000-0000-0000-000000001002',
  'chat_attachment',
  'users/00000000-0000-0000-0000-000000001002/chat_attachment/00000000-0000-0000-0000-000000001201.jpg',
  'image/jpeg',
  1024,
  '00000000-0000-0000-0000-000000001202',
  'ready'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.messages (conversation_id, sender_id, content)
VALUES
  (
    '00000000-0000-0000-0000-000000001101',
    '00000000-0000-0000-0000-000000001002',
    '[IMAGE] r2://00000000-0000-0000-0000-000000001002/00000000-0000-0000-0000-000000001201'
  ),
  (
    '00000000-0000-0000-0000-000000001102',
    '00000000-0000-0000-0000-000000001003',
    '[IMAGE] r2://00000000-0000-0000-0000-000000001002/00000000-0000-0000-0000-000000001201'
  );

SELECT extensions.plan(6);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000001001',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000001001","role":"authenticated"}',
  true
);

SELECT extensions.is(
  public.delete_conversation_messages_v1(
    '00000000-0000-0000-0000-000000001101'
  ),
  true,
  'a participant can clear their conversation'
);

RESET ROLE;

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.chat_media_cleanup_queue
    WHERE media_id = '00000000-0000-0000-0000-000000001201'
  ),
  0,
  'shared attachment is retained while another message still references it'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id = '00000000-0000-0000-0000-000000001102'
  ),
  1,
  'clearing one chat preserves messages in another conversation'
);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000001001',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000001001","role":"authenticated"}',
  true
);

SELECT extensions.is(
  public.delete_conversation_messages_v1(
    '00000000-0000-0000-0000-000000001102'
  ),
  true,
  'a participant can clear the other conversation'
);

RESET ROLE;

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.chat_media_cleanup_queue
    WHERE media_id = '00000000-0000-0000-0000-000000001201'
      AND requested_by = '00000000-0000-0000-0000-000000001001'
      AND status = 'pending'
  ),
  1,
  'unreferenced attachments owned by either participant enter the cleanup queue'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id IN (
      '00000000-0000-0000-0000-000000001101',
      '00000000-0000-0000-0000-000000001102'
    )
  ),
  0,
  'clearing conversations removes their messages after queueing eligible media'
);

SELECT * FROM extensions.finish();
ROLLBACK;

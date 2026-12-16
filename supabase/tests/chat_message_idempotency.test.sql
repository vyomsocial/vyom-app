BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT plan(6);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000401', 'authenticated', 'authenticated',
   'vyom-idempotency-a@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
   '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000402', 'authenticated', 'authenticated',
   'vyom-idempotency-b@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
   '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.conversations (id, participant_a, participant_b)
VALUES
  ('00000000-0000-0000-0000-000000000411',
   '00000000-0000-0000-0000-000000000401'::uuid,
   '00000000-0000-0000-0000-000000000402'::uuid),
  ('00000000-0000-0000-0000-000000000412',
   '00000000-0000-0000-0000-000000000401'::uuid,
   '00000000-0000-0000-0000-000000000402'::uuid)
ON CONFLICT (id) DO NOTHING;

SELECT lives_ok(
  $$INSERT INTO public.messages
      (conversation_id, sender_id, sender_name, content, client_message_id)
    VALUES
      ('00000000-0000-0000-0000-000000000411',
       '00000000-0000-0000-0000-000000000401'::uuid, 'A', 'same attachment',
       '00000000-0000-0000-0000-000000000421'::uuid)$$,
  'Initial idempotent message insert succeeds'
);

SELECT throws_ok(
  $$INSERT INTO public.messages
      (conversation_id, sender_id, sender_name, content, client_message_id)
    VALUES
      ('00000000-0000-0000-0000-000000000411',
       '00000000-0000-0000-0000-000000000401'::uuid, 'A', 'duplicate retry',
       '00000000-0000-0000-0000-000000000421'::uuid)$$,
  '23505', NULL,
  'Same sender and conversation cannot insert a duplicate retry key'
);

SELECT lives_ok(
  $$INSERT INTO public.messages
      (conversation_id, sender_id, sender_name, content, client_message_id)
    VALUES
      ('00000000-0000-0000-0000-000000000411',
       '00000000-0000-0000-0000-000000000402'::uuid, 'B', 'other sender',
       '00000000-0000-0000-0000-000000000421'::uuid)$$,
  'Idempotency key is scoped to the sender'
);

SELECT lives_ok(
  $$INSERT INTO public.messages
      (conversation_id, sender_id, sender_name, content, client_message_id)
    VALUES
      ('00000000-0000-0000-0000-000000000412',
       '00000000-0000-0000-0000-000000000401'::uuid, 'A', 'other conversation',
       '00000000-0000-0000-0000-000000000421'::uuid)$$,
  'Idempotency key is scoped to the conversation'
);

SELECT lives_ok(
  $$INSERT INTO public.messages
      (conversation_id, sender_id, sender_name, content, client_message_id)
    VALUES
      ('00000000-0000-0000-0000-000000000411',
       '00000000-0000-0000-0000-000000000401'::uuid, 'A', 'legacy message', NULL)$$,
  'Legacy messages without a client key remain supported'
);

SELECT is(
  (SELECT count(*)::int FROM public.messages
   WHERE conversation_id = '00000000-0000-0000-0000-000000000411'
     AND sender_id = '00000000-0000-0000-0000-000000000401'::uuid
     AND client_message_id = '00000000-0000-0000-0000-000000000421'::uuid),
  1,
  'Only one message row references the retry key and attachment'
);

SELECT * FROM finish();
ROLLBACK;

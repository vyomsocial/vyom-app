BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(6);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000951', 'authenticated',
   'authenticated', 'ticket-user-a@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000952', 'authenticated',
   'authenticated', 'ticket-user-b@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000951', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000951","role":"authenticated"}', true);

INSERT INTO public.support_tickets (id, user_id, subject, category, message, priority)
VALUES (
  '00000000-0000-0000-0000-000000000961',
  '00000000-0000-0000-0000-000000000951',
  'Cannot upload profile photo',
  'profile_issues',
  'Uploading a PNG image fails on my profile screen.',
  'high'
);

SELECT extensions.ok(
  (SELECT ticket_number LIKE 'VYOM-%' FROM public.support_tickets WHERE id = '00000000-0000-0000-0000-000000000961'),
  'Ticket creation auto-generates unique VYOM-YYYY-XXXXXX ticket_number'
);

SELECT extensions.is(
  (SELECT status FROM public.support_tickets WHERE id = '00000000-0000-0000-0000-000000000961'),
  'open',
  'New ticket starts in open status'
);

INSERT INTO public.support_ticket_messages (ticket_id, sender_id, sender_type, message)
VALUES (
  '00000000-0000-0000-0000-000000000961',
  '00000000-0000-0000-0000-000000000951',
  'member',
  'Following up with screenshot details.'
);

SELECT extensions.is(
  (SELECT count(*) FROM public.support_ticket_messages WHERE ticket_id = '00000000-0000-0000-0000-000000000961'),
  1::bigint,
  'Owner can add reply message to own ticket'
);

-- User B isolation check
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000952', true);
SELECT set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-000000000952","role":"authenticated"}', true);

SELECT extensions.is(
  (SELECT count(*) FROM public.support_tickets WHERE id = '00000000-0000-0000-0000-000000000961'),
  0::bigint,
  'User B cannot read User A support ticket'
);

SELECT extensions.is(
  (SELECT count(*) FROM public.support_ticket_messages WHERE ticket_id = '00000000-0000-0000-0000-000000000961'),
  0::bigint,
  'User B cannot read User A support ticket messages'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.support_ticket_messages (ticket_id, sender_id, sender_type, message)
    VALUES ('00000000-0000-0000-0000-000000000961', '00000000-0000-0000-0000-000000000952', 'admin', 'Spoofed admin reply')$$,
  '42501',
  NULL,
  'Non-admin user cannot spoof admin reply on another user ticket'
);

SELECT * FROM extensions.finish();
ROLLBACK;

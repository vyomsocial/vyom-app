BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000901', 'authenticated', 'authenticated',
   'teen-chat-a@example.invalid', '', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000902', 'authenticated', 'authenticated',
   'teen-chat-b@example.invalid', '', now(), '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000903', 'authenticated', 'authenticated',
   'teen-chat-adult@example.invalid', '', now(), '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth_private)
VALUES
  (
    '00000000-0000-0000-0000-000000000901',
    ((CURRENT_DATE - INTERVAL '15 years')::date::timestamp AT TIME ZONE 'UTC')
  ),
  (
    '00000000-0000-0000-0000-000000000902',
    ((CURRENT_DATE - INTERVAL '16 years')::date::timestamp AT TIME ZONE 'UTC')
  ),
  (
    '00000000-0000-0000-0000-000000000903',
    ((CURRENT_DATE - INTERVAL '20 years')::date::timestamp AT TIME ZONE 'UTC')
  )
ON CONFLICT (user_id) DO UPDATE
SET date_of_birth_private = EXCLUDED.date_of_birth_private;

INSERT INTO public.profiles (id, age, is_private)
VALUES
  ('00000000-0000-0000-0000-000000000901', 15, true),
  ('00000000-0000-0000-0000-000000000902', 16, true),
  ('00000000-0000-0000-0000-000000000903', 20, false)
ON CONFLICT (id) DO UPDATE
SET age = EXCLUDED.age, is_private = EXCLUDED.is_private;

INSERT INTO public.friend_requests (requester_id, recipient_id, status)
VALUES (
  '00000000-0000-0000-0000-000000000901',
  '00000000-0000-0000-0000-000000000902',
  'accepted'
)
ON CONFLICT (requester_id, recipient_id) DO UPDATE
SET status = EXCLUDED.status;

INSERT INTO public.conversations (id, participant_a, participant_b)
VALUES
  (
    '00000000-0000-0000-0000-000000000941',
    '00000000-0000-0000-0000-000000000901',
    '00000000-0000-0000-0000-000000000902'
  ),
  (
    '00000000-0000-0000-0000-000000000942',
    '00000000-0000-0000-0000-000000000901',
    '00000000-0000-0000-0000-000000000903'
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.communities (
  id, name, category, description, requires_approval, created_by
)
VALUES
  (
    '00000000-0000-0000-0000-000000000961',
    'Teen age-matched community',
    'Social',
    'Age-matched teen fixture',
    false,
    '00000000-0000-0000-0000-000000000901'
  ),
  (
    '00000000-0000-0000-0000-000000000962',
    'Adult age-matched community',
    'Social',
    'Age-matched adult fixture',
    false,
    '00000000-0000-0000-0000-000000000903'
  )
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.community_members (community_id, user_id, role, status)
VALUES
  (
    '00000000-0000-0000-0000-000000000961',
    '00000000-0000-0000-0000-000000000901',
    'admin',
    'active'
  ),
  (
    '00000000-0000-0000-0000-000000000962',
    '00000000-0000-0000-0000-000000000903',
    'admin',
    'active'
  )
ON CONFLICT (community_id, user_id) DO NOTHING;

INSERT INTO public.community_posts (
  user_id, author_name, community_id, visibility, circle_name,
  title, content, post_type, tags
)
VALUES (
  '00000000-0000-0000-0000-000000000903',
  'Adult author',
  NULL,
  'public',
  'Explore',
  'adult-age-matched-post',
  'Visible only to the same age bracket',
  'conversation',
  ARRAY[]::text[]
);

SELECT extensions.plan(18);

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

SELECT extensions.ok(
  private.vyom_users_same_age_bracket_v1(
    '00000000-0000-0000-0000-000000000901',
    '00000000-0000-0000-0000-000000000902'
  ),
  'verified teens are in the same social age bracket'
);

SELECT extensions.is(
  private.vyom_users_same_age_bracket_v1(
    '00000000-0000-0000-0000-000000000901',
    '00000000-0000-0000-0000-000000000903'
  ),
  false,
  'teen social interactions cannot cross into adult accounts'
);

SELECT extensions.ok(
  public.vyom_can_message_user_v1(
    '00000000-0000-0000-0000-000000000902'
  ),
  'accepted, age-matched teen connections can use social chat'
);

SELECT extensions.is(
  public.vyom_can_message_user_v1(
    '00000000-0000-0000-0000-000000000903'
  ),
  false,
  'the message authorization helper rejects teen-to-adult chat'
);

SELECT extensions.lives_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000902'
    )$$,
  'same-age teen participants can create a conversation'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000903'
    )$$,
  '42501',
  NULL,
  'conversation creation rejects teen-to-adult requests'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.messages (conversation_id, sender_id, content)
    VALUES (
      '00000000-0000-0000-0000-000000000941',
      '00000000-0000-0000-0000-000000000901',
      'age-matched social message'
    )$$,
  'RLS allows a teen to send a message to an age-matched connection'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.messages (conversation_id, sender_id, content)
    VALUES (
      '00000000-0000-0000-0000-000000000942',
      '00000000-0000-0000-0000-000000000901',
      'cross-age message must be rejected'
    )$$,
  '42501',
  NULL,
  'RLS blocks teen messages in an adult conversation'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      '00000000-0000-0000-0000-000000000901',
      '00000000-0000-0000-0000-000000000902'
    )$$,
  'same-age teen follows remain available'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (
      '00000000-0000-0000-0000-000000000901',
      '00000000-0000-0000-0000-000000000903'
    )$$,
  '42501',
  NULL,
  'teen follow writes cannot target adult accounts'
);

SELECT extensions.throws_ok(
  $$SELECT public.send_friend_request(
      '00000000-0000-0000-0000-000000000903'
    )$$,
  '42501',
  NULL,
  'the friend-request RPC rejects cross-age requests'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_start_call_v1(
      '00000000-0000-0000-0000-000000000951',
      '00000000-0000-0000-0000-000000000941',
      '00000000-0000-0000-0000-000000000902',
      'voice'
    )$$,
  '42501',
  NULL,
  'same-age teen messaging does not grant calling access'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000902',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000902","role":"authenticated"}',
  true
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.community_members (
      community_id, user_id, role, status
    )
    VALUES (
      '00000000-0000-0000-0000-000000000961',
      '00000000-0000-0000-0000-000000000902',
      'member',
      'active'
    )$$,
  'teens can join a community owned by their age bracket'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.community_members (
      community_id, user_id, role, status
    )
    VALUES (
      '00000000-0000-0000-0000-000000000962',
      '00000000-0000-0000-0000-000000000902',
      'member',
      'active'
    )$$,
  '42501',
  NULL,
  'teen accounts cannot join adult-owned communities'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.community_posts (
      user_id, author_name, community_id, visibility, circle_name,
      title, content, post_type, tags
    )
    VALUES (
      '00000000-0000-0000-0000-000000000902',
      'Teen author',
      NULL,
      'public',
      'Explore',
      'teen-age-matched-post',
      'Teen social Explore post',
      'conversation',
      ARRAY[]::text[]
    )$$,
  'teen accounts retain age-matched public Explore posting'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.community_posts
    WHERE title = 'adult-age-matched-post'
  ),
  0,
  'teen Explore reads do not expose adult-authored posts'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.community_messages (
      community_id, sender_id, sender_name, content
    )
    VALUES (
      '00000000-0000-0000-0000-000000000961',
      '00000000-0000-0000-0000-000000000902',
      'Teen author',
      'Age-matched group message'
    )$$,
  'age-matched teens retain community group messaging'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.community_messages (
      community_id, sender_id, sender_name, content
    )
    VALUES (
      '00000000-0000-0000-0000-000000000962',
      '00000000-0000-0000-0000-000000000902',
      'Teen author',
      'Cross-age group message must be rejected'
    )$$,
  '42501',
  NULL,
  'teen accounts cannot post to adult-owned community chats'
);

RESET ROLE;
SELECT * FROM extensions.finish();
ROLLBACK;

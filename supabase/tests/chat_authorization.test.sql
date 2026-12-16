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
  ('00000000-0000-0000-0000-000000000101', 'authenticated', 'authenticated',
    'vyom-authz-a@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000102', 'authenticated', 'authenticated',
    'vyom-authz-b@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000103', 'authenticated', 'authenticated',
    'vyom-authz-c@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000104', 'authenticated', 'authenticated',
    'vyom-authz-outsider@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, is_private, avatar_url, avatar_urls)
VALUES
  ('00000000-0000-0000-0000-000000000101', false),
  (
    '00000000-0000-0000-0000-000000000102',
    false,
    'https://storage.example.invalid/storage/v1/object/public/photos/00000000-0000-0000-0000-000000000102/legacy.jpg',
    ARRAY['https://storage.example.invalid/storage/v1/object/public/photos/00000000-0000-0000-0000-000000000102/legacy.jpg']
  ),
  (
    '00000000-0000-0000-0000-000000000103',
    false,
    'https://storage.example.invalid/storage/v1/object/public/photos/00000000-0000-0000-0000-000000000103/public.jpg',
    ARRAY['https://storage.example.invalid/storage/v1/object/public/photos/00000000-0000-0000-0000-000000000103/public.jpg']
  ),
  ('00000000-0000-0000-0000-000000000104', false)
ON CONFLICT (id) DO UPDATE
SET is_private = EXCLUDED.is_private,
    avatar_url = EXCLUDED.avatar_url,
    avatar_urls = EXCLUDED.avatar_urls;

INSERT INTO public.profile_visibility (
  user_id, profile_visibility, photo_visibility
)
VALUES (
  '00000000-0000-0000-0000-000000000102',
  'private',
  'connections'
)
ON CONFLICT (user_id) DO UPDATE
SET profile_visibility = EXCLUDED.profile_visibility,
    photo_visibility = EXCLUDED.photo_visibility;

INSERT INTO public.friend_requests (requester_id, recipient_id, status)
VALUES
  ('00000000-0000-0000-0000-000000000101',
    '00000000-0000-0000-0000-000000000102', 'pending'),
  ('00000000-0000-0000-0000-000000000101',
    '00000000-0000-0000-0000-000000000103', 'pending')
ON CONFLICT (requester_id, recipient_id) DO UPDATE
SET status = EXCLUDED.status;

INSERT INTO public.conversations (id, participant_a, participant_b)
VALUES (
  '00000000-0000-0000-0000-000000000301',
  '00000000-0000-0000-0000-000000000101',
  '00000000-0000-0000-0000-000000000102'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.messages (conversation_id, sender_id, content)
VALUES (
  '00000000-0000-0000-0000-000000000301',
  '00000000-0000-0000-0000-000000000101',
  '[IMAGE] vyom-private://profile-photos/chat/00000000-0000-0000-0000-000000000301/00000000-0000-0000-0000-000000000101/existing.jpg'
);

INSERT INTO public.calls (
  id, conversation_id, caller_id, receiver_id, call_type, status
)
VALUES (
  '00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000301',
  '00000000-0000-0000-0000-000000000101',
  '00000000-0000-0000-0000-000000000102',
  'voice',
  'ringing'
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO storage.objects (bucket_id, name, metadata)
VALUES
  (
    'private-profile-media',
    '00000000-0000-0000-0000-000000000101/gallery/owner.jpg',
    '{"mimetype":"image/jpeg","size":1024}'::jsonb
  ),
  (
    'private-profile-media',
    '00000000-0000-0000-0000-000000000102/gallery/private.jpg',
    '{"mimetype":"image/jpeg","size":1024}'::jsonb
  ),
  (
    'photos',
    '00000000-0000-0000-0000-000000000102/legacy.jpg',
    '{"mimetype":"image/jpeg","size":1024}'::jsonb
  ),
  (
    'photos',
    '00000000-0000-0000-0000-000000000103/public.jpg',
    '{"mimetype":"image/jpeg","size":1024}'::jsonb
  ),
  (
    'profile-photos',
    'chat/00000000-0000-0000-0000-000000000301/00000000-0000-0000-0000-000000000101/existing.jpg',
    '{"mimetype":"image/jpeg","size":1024}'::jsonb
  )
ON CONFLICT (bucket_id, name) DO NOTHING;

INSERT INTO realtime.messages (topic, extension, payload, private)
VALUES (
  'vyom_call:00000000-0000-0000-0000-000000000201',
  'broadcast',
  '{"event":"candidate","payload":{"candidate":"fixture"}}'::jsonb,
  true
);

SELECT extensions.plan(87);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'realtime'
      AND tablename = 'messages'
      AND policyname IN (
        'calls_chat_authorization_read_guard_v1',
        'calls_chat_authorization_send_guard_v1'
      )
  ),
  2,
  'both chat call-signal guard policies exist after migration'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'realtime'
      AND tablename = 'messages'
      AND policyname IN (
        'calls_chat_authorization_read_guard_v1',
        'calls_chat_authorization_send_guard_v1'
      )
      AND permissive = 'RESTRICTIVE'
  ),
  2,
  'chat call-signal guards remain restrictive'
);

SELECT extensions.is(
  (
    SELECT public
    FROM storage.buckets
    WHERE id = 'verification-docs'
  ),
  false,
  'verification documents bucket remains private'
);

SELECT extensions.is(
  (
    SELECT allowed_mime_types
    FROM storage.buckets
    WHERE id = 'verification-docs'
  ),
  ARRAY['image/jpeg', 'video/mp4']::text[],
  'verification bucket MIME types match the selfie and video upload flows'
);

SET LOCAL ROLE authenticated;

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.lives_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'verification-docs',
      '00000000-0000-0000-0000-000000000101/test-selfie.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  'verification-media owner can upload to their own UID path'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'verification-docs',
      '00000000-0000-0000-0000-000000000102/forbidden.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'verification-media upload cannot target another user path'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'verification-docs'
      AND name = '00000000-0000-0000-0000-000000000101/test-selfie.jpg'
  ),
  1,
  'verification-media owner can read their own upload'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000102',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000102","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'verification-docs'
      AND name = '00000000-0000-0000-0000-000000000101/test-selfie.jpg'
  ),
  0,
  'another user cannot read verification media'
);

SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000102","role":"authenticated","app_metadata":{"role":"admin"}}',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'verification-docs'
      AND name = '00000000-0000-0000-0000-000000000101/test-selfie.jpg'
  ),
  1,
  'authorized verification admin can read submitted media'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (
    SELECT is_private
    FROM public.profiles
    WHERE id = '00000000-0000-0000-0000-000000000102'
  ),
  false,
  'profile visibility fixture leaves profiles.is_private false'
);

SELECT extensions.is(
  (public.get_profile_access_status_v1(
    '00000000-0000-0000-0000-000000000102'
  ) ->> 'is_private')::boolean,
  true,
  'profile_visibility private is enforced when profiles.is_private is false'
);

SELECT extensions.ok(
  has_table_privilege('authenticated', 'storage.objects', 'SELECT'),
  'authenticated role has SELECT so storage read tests exercise RLS'
);

SELECT extensions.ok(
  has_table_privilege('authenticated', 'storage.objects', 'INSERT'),
  'authenticated role has INSERT so storage upload tests exercise RLS'
);

SELECT extensions.ok(
  (
    SELECT file_size_limit > 0 AND file_size_limit <= 10485760
    FROM storage.buckets
    WHERE id = 'photos'
  ),
  'photos bucket has a server-side limit no higher than 10 MB'
);

SELECT extensions.ok(
  (
    SELECT 'video/mp4' = ANY(allowed_mime_types)
    FROM storage.buckets
    WHERE id = 'photos'
  ),
  'photos bucket retains the supported reel video MIME type'
);

SELECT extensions.lives_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      '00000000-0000-0000-0000-000000000101/community-post.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  'authenticated user can upload a public post image under their own path'
);

SELECT extensions.lives_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      'reels/00000000-0000-0000-0000-000000000101/reel.mp4',
      '{"mimetype":"video/mp4","size":1024}'::jsonb
    )$$,
  'authenticated user can upload a public reel under their own path'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      '00000000-0000-0000-0000-000000000101/oversized-image.jpg',
      '{"mimetype":"image/jpeg","size":10485761}'::jsonb
    )$$,
  '42501',
  NULL,
  'Storage RLS denies an oversized post image'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      'reels/00000000-0000-0000-0000-000000000101/oversized-reel.mp4',
      '{"mimetype":"video/mp4","size":10485761}'::jsonb
    )$$,
  '42501',
  NULL,
  'Storage RLS denies an oversized reel video'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      '00000000-0000-0000-0000-000000000101/invalid.svg',
      '{"mimetype":"image/svg+xml","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'Storage RLS denies an unsupported MIME type'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'photos',
      '00000000-0000-0000-0000-000000000102/forged.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'authenticated user cannot upload public media under another user path'
);

SELECT extensions.ok(
  has_table_privilege('anon', 'storage.objects', 'SELECT'),
  'anon role has SELECT so public URL tests exercise storage RLS'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000103/public.jpg'
  ),
  1,
  'public profile photo remains readable when no photo visibility preference exists'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'private-profile-media'
      AND name = '00000000-0000-0000-0000-000000000101/gallery/owner.jpg'
  ),
  1,
  'media owner can read their own protected profile photo'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'private-profile-media'
      AND name = '00000000-0000-0000-0000-000000000102/gallery/private.jpg'
  ),
  0,
  'unapproved user cannot read a private profile photo'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'private-profile-media',
      '00000000-0000-0000-0000-000000000102/gallery/forged.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'authenticated uploader cannot upload into another user profile path'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'private-profile-media',
      '00000000-0000-0000-0000-000000000101/gallery/invalid.svg',
      '{"mimetype":"image/svg+xml","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'profile media upload rejects an unapproved MIME type'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'private-profile-media',
      '00000000-0000-0000-0000-000000000101/gallery/too-large.jpg',
      '{"mimetype":"image/jpeg","size":10485761}'::jsonb
    )$$,
  '42501',
  NULL,
  'profile media upload rejects files larger than 10 MB'
);

SET LOCAL ROLE anon;
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claims', '{}', true);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000102/legacy.jpg'
  ),
  0,
  'legacy public photo URL for a profile with private visibility is denied'
);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000102'
    )$$,
  '42501',
  'This user is not authorized for a conversation',
  'unapproved user cannot open private-profile conversation'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.messages (conversation_id, sender_id, content)
    VALUES (
      '00000000-0000-0000-0000-000000000301',
      auth.uid(),
      'unapproved private-profile message'
    )$$,
  '42501',
  NULL,
  'unapproved user cannot send messages in an existing private conversation'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (
      'vyom-authz-private-direct-insert',
      '00000000-0000-0000-0000-000000000101',
      '00000000-0000-0000-0000-000000000102'
    )$$,
  '42501',
  NULL,
  'direct REST-style conversation insert cannot bypass private approval'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (
      'vyom-authz-spoof-participants',
      '00000000-0000-0000-0000-000000000102',
      '00000000-0000-0000-0000-000000000103'
    )$$,
  '42501',
  NULL,
  'caller cannot spoof both conversation participants'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.friend_requests (requester_id, recipient_id, status)
    VALUES (
      '00000000-0000-0000-0000-000000000101',
      '00000000-0000-0000-0000-000000000102',
      'accepted'
    )$$,
  '42501',
  NULL,
  'requester cannot directly create an accepted approval'
);

SELECT extensions.throws_ok(
  $$UPDATE public.friend_requests
    SET status = 'accepted'
    WHERE requester_id = '00000000-0000-0000-0000-000000000101'
      AND recipient_id = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'requester cannot directly approve their own request'
);

SELECT extensions.is(
  public.send_friend_request('00000000-0000-0000-0000-000000000102')
    ->> 'status',
  'pending',
  'private-profile request remains pending until recipient approval'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000102',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000102","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (public.respond_friend_request(
    (
      SELECT id
      FROM public.friend_requests
      WHERE requester_id = '00000000-0000-0000-0000-000000000101'
        AND recipient_id = '00000000-0000-0000-0000-000000000102'
        AND status = 'pending'
    ),
    true
  ) ->> 'accepted')::boolean,
  true,
  'recipient can approve a pending private-profile request'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.lives_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000102'
    )$$,
  'approved private connection can open a conversation'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'private-profile-media'
      AND name = '00000000-0000-0000-0000-000000000102/gallery/private.jpg'
  ),
  1,
  'approved connection can read private profile media'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000102/legacy.jpg'
  ),
  1,
  'approved connection can read a protected legacy photo through RLS'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.conversations
    WHERE id = '00000000-0000-0000-0000-000000000301'
  ),
  1,
  'authorized participant can read their conversation before blocking'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id = '00000000-0000-0000-0000-000000000301'
  ),
  1,
  'authorized participant can read chat history before blocking'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.get_chat_partner_profiles_v1(
      ARRAY['00000000-0000-0000-0000-000000000102'::uuid]
    )
  ),
  1,
  'authorized chat partner profile RPC returns the other participant before blocking'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'profile-photos'
      AND name = 'chat/00000000-0000-0000-0000-000000000301/00000000-0000-0000-0000-000000000101/existing.jpg'
  ),
  1,
  'authorized participant can read an attached chat image'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (
      'vyom-authz-reversed-participants',
      '00000000-0000-0000-0000-000000000102',
      '00000000-0000-0000-0000-000000000101'
    )$$,
  '42501',
  NULL,
  'direct insert cannot reverse participant ordering to create a duplicate'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.messages (conversation_id, sender_id, content)
    SELECT c.id, auth.uid(), 'authorized private chat'
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000102'$$,
  'approved private connection can send a message'
);

SELECT extensions.is(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000000102',
    'block',
    true
  ),
  true,
  'user can block the other participant through the authorized RPC'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000102',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000102","role":"authenticated"}',
  true
);

SELECT set_config(
  'realtime.topic',
  'typing:00000000-0000-0000-0000-000000000301',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM realtime.messages
    WHERE topic = 'typing:00000000-0000-0000-0000-000000000301'
  ),
  0,
  'blocked participant cannot read or subscribe to the typing topic'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    VALUES (
      'typing:00000000-0000-0000-0000-000000000301',
      'broadcast',
      '{"is_typing":true}'::jsonb,
      true
    )$$,
  '42501',
  NULL,
  'blocked participant cannot send a typing broadcast'
);

SELECT extensions.ok(
  NOT has_table_privilege('authenticated', 'public.calls', 'INSERT'),
  'authenticated role cannot insert calls directly'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.calls (
      id, conversation_id, caller_id, receiver_id, call_type
    )
    VALUES (
      '00000000-0000-0000-0000-000000000202',
      '00000000-0000-0000-0000-000000000301',
      auth.uid(),
      '00000000-0000-0000-0000-000000000101',
      'voice'
    )$$,
  '42501',
  NULL,
  'direct calls-table insert is denied'
);

SELECT extensions.ok(
  has_table_privilege('authenticated', 'realtime.messages', 'SELECT'),
  'authenticated role has SELECT so Realtime signal reads exercise RLS'
);

SELECT extensions.ok(
  has_table_privilege('authenticated', 'realtime.messages', 'INSERT'),
  'authenticated role has INSERT so Realtime signal sends exercise RLS'
);

SELECT set_config(
  'realtime.topic',
  'vyom_call:00000000-0000-0000-0000-000000000201',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM realtime.messages
    WHERE topic = 'vyom_call:00000000-0000-0000-0000-000000000201'
  ),
  0,
  'blocked user cannot read Realtime call signaling'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    VALUES (
      'vyom_call:00000000-0000-0000-0000-000000000201',
      'broadcast',
      '{"event":"candidate","payload":{"candidate":"blocked"}}'::jsonb,
      true
    )$$,
  '42501',
  NULL,
  'blocked user cannot send Realtime call signaling'
);

SELECT extensions.throws_ok(
  $$INSERT INTO storage.objects (bucket_id, name, metadata)
    VALUES (
      'profile-photos',
      'chat/00000000-0000-0000-0000-000000000301/00000000-0000-0000-0000-000000000102/blocked.jpg',
      '{"mimetype":"image/jpeg","size":1024}'::jsonb
    )$$,
  '42501',
  NULL,
  'blocked user cannot upload an image for the blocked conversation'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.conversations
    WHERE id = '00000000-0000-0000-0000-000000000301'
  ),
  0,
  'blocked participant cannot read the existing conversation'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id = '00000000-0000-0000-0000-000000000301'
  ),
  0,
  'blocked participant cannot read existing message history'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.get_chat_partner_profiles_v1(
      ARRAY['00000000-0000-0000-0000-000000000101'::uuid]
    )
  ),
  0,
  'blocked participant cannot retrieve the other profile through the chat partner RPC'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'private-profile-media'
      AND name = '00000000-0000-0000-0000-000000000101/gallery/owner.jpg'
  ),
  0,
  'blocked participant cannot read the other user profile photo'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000101'
    )$$,
  '42501',
  'This user is not authorized for a conversation',
  'block prevents creating or reopening a conversation'
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.messages (conversation_id, sender_id, content)
    SELECT c.id, auth.uid(), 'blocked message'
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000102'$$,
  '42501',
  NULL,
  'block prevents sending in an existing conversation'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_start_call_v1(
      '00000000-0000-0000-0000-000000000201',
      (
        SELECT c.id
        FROM public.conversations c
        WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
          AND c.participant_b = '00000000-0000-0000-0000-000000000102'
        LIMIT 1
      ),
      '00000000-0000-0000-0000-000000000101',
      'voice'
    )$$,
  '42501',
  'This user is not authorized for a call',
  'block prevents initiating a call'
);

SELECT extensions.throws_ok(
  $$UPDATE public.explore_user_controls
    SET control = 'mute'
    WHERE user_id = '00000000-0000-0000-0000-000000000101'
      AND target_user_id = '00000000-0000-0000-0000-000000000102'$$,
  '42501',
  NULL,
  'a user cannot modify another user block setting through REST'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000102'
    )$$,
  '42501',
  'This user is not authorized for a conversation',
  'block owner is also denied conversation access in the opposite direction'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.conversations
    WHERE id = '00000000-0000-0000-0000-000000000301'
  ),
  0,
  'block owner cannot read the existing conversation'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id = '00000000-0000-0000-0000-000000000301'
  ),
  0,
  'block owner cannot read existing message history'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.get_chat_partner_profiles_v1(
      ARRAY['00000000-0000-0000-0000-000000000102'::uuid]
    )
  ),
  0,
  'block owner cannot retrieve the other profile through the chat partner RPC'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'private-profile-media'
      AND name = '00000000-0000-0000-0000-000000000102/gallery/private.jpg'
  ),
  0,
  'block owner cannot read the other user profile photo'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM storage.objects
    WHERE bucket_id = 'profile-photos'
      AND name = 'chat/00000000-0000-0000-0000-000000000301/00000000-0000-0000-0000-000000000101/existing.jpg'
  ),
  0,
  'block owner cannot read an existing chat attachment'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000103',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000103","role":"authenticated"}',
  true
);

SELECT extensions.lives_ok(
  $$SELECT public.vyom_get_or_create_conversation(
      '00000000-0000-0000-0000-000000000101'
    )$$,
  'public-profile direct messaging behavior remains available'
);

SELECT extensions.lives_ok(
  $$INSERT INTO public.messages (
      conversation_id, sender_id, content
    )
    SELECT c.id, auth.uid(), 'authorized public-profile message'
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  'public-profile participant can send a real message'
);

RESET ROLE;

INSERT INTO realtime.messages (topic, extension, payload, private)
SELECT
  'typing:' || c.id,
  'broadcast',
  '{"is_typing":true}'::jsonb,
  false
FROM public.conversations c
WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
  AND c.participant_b = '00000000-0000-0000-0000-000000000103';

SET LOCAL ROLE authenticated;

SELECT set_config(
  'realtime.topic',
  'typing:' || (
    SELECT id
    FROM public.conversations
    WHERE participant_a = '00000000-0000-0000-0000-000000000101'
      AND participant_b = '00000000-0000-0000-0000-000000000103'
  ),
  true
);

SELECT extensions.lives_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"is_typing":true}'::jsonb,
      true
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  'authenticated conversation participant can send minimal typing state'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"is_typing":true}'::jsonb,
      false
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'typing broadcasts are rejected on public channels'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"is_typing":true,"user_id":"00000000-0000-0000-0000-000000000101"}'::jsonb,
      true
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'typing payload cannot forge a sender identity'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"is_typing":"true"}'::jsonb,
      true
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'typing payload rejects malformed state types'
);

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"event":"new_message","payload":{"id":"fake","sender_id":"00000000-0000-0000-0000-000000000103","content":"fake"}}'::jsonb,
      true
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'message rows cannot be injected through the typing topic'
);

RESET request.jwt.claim.sub;
RESET request.jwt.claims;

SELECT extensions.throws_ok(
  $$INSERT INTO realtime.messages (topic, extension, payload, private)
    SELECT
      'typing:' || c.id,
      'broadcast',
      '{"is_typing":true}'::jsonb,
      true
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'typing broadcast requires an authenticated user identity'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000103',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000103","role":"authenticated"}',
  true
);

SELECT extensions.throws_ok(
  $$INSERT INTO public.messages (
      conversation_id, sender_id, content
    )
    SELECT c.id, '00000000-0000-0000-0000-000000000101',
      'spoofed sender'
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
      AND c.participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'sender_id cannot be spoofed'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000104',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000104","role":"authenticated"}',
  true
);

SELECT set_config(
  'realtime.topic',
  'typing:' || (
    SELECT id
    FROM public.conversations
    WHERE participant_a = '00000000-0000-0000-0000-000000000101'
      AND participant_b = '00000000-0000-0000-0000-000000000103'
  ),
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM realtime.messages
    WHERE topic = 'typing:' || (
      SELECT id
      FROM public.conversations
      WHERE participant_a = '00000000-0000-0000-0000-000000000101'
        AND participant_b = '00000000-0000-0000-0000-000000000103'
    )
  ),
  0,
  'non-participant cannot read or subscribe to a private typing topic'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.conversations
    WHERE participant_a = '00000000-0000-0000-0000-000000000101'
      AND participant_b = '00000000-0000-0000-0000-000000000103'
  ),
  0,
  'non-participant cannot read a conversation'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000101","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM realtime.messages
    WHERE topic = 'typing:' || (
      SELECT id
      FROM public.conversations
      WHERE participant_a = '00000000-0000-0000-0000-000000000101'
        AND participant_b = '00000000-0000-0000-0000-000000000103'
    )
  ),
  1,
  'authorized participant can read the private typing topic'
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM realtime.messages
    WHERE topic = 'typing:' || (
      SELECT id
      FROM public.conversations
      WHERE participant_a = '00000000-0000-0000-0000-000000000101'
        AND participant_b = '00000000-0000-0000-0000-000000000103'
    )
      AND private = false
  ),
  0,
  'authorized participant cannot read typing broadcasts on a non-private channel'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000104',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000104","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE content = 'authorized private chat'
  ),
  0,
  'non-participant cannot read messages'
);

SELECT extensions.throws_ok(
  $$UPDATE public.conversations
    SET auto_delete_hours = 24
    WHERE participant_a = '00000000-0000-0000-0000-000000000101'
      AND participant_b = '00000000-0000-0000-0000-000000000103'$$,
  '42501',
  NULL,
  'non-participant cannot directly modify conversation state'
);

SELECT extensions.throws_ok(
  $$SELECT public.set_conversation_auto_delete_v1(
      (
        SELECT c.id
        FROM public.conversations c
        WHERE c.participant_a = '00000000-0000-0000-0000-000000000101'
          AND c.participant_b = '00000000-0000-0000-0000-000000000103'
        LIMIT 1
      ),
      24
    )$$,
  'P0001',
  'Conversation not found or access denied',
  'non-participant cannot modify conversation state through RPC'
);

RESET ROLE;

SELECT extensions.is(
  (
    SELECT count(*)::integer
    FROM public.messages
    WHERE conversation_id = '00000000-0000-0000-0000-000000000301'
  ),
  2,
  'blocking preserves existing messages while hiding them from both users'
);

SELECT * FROM extensions.finish();
ROLLBACK;

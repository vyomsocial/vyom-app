BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT plan(25);

-- Fixture users matching auth.users schema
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
    'vyom-batch2-applicant@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000102', 'authenticated', 'authenticated',
    'vyom-batch2-admin@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000103', 'authenticated', 'authenticated',
    'vyom-batch2-private@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000104', 'authenticated', 'authenticated',
    'vyom-batch2-blocked@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
    '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, first_name, age, is_private, is_suspended, is_incognito)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'Applicant', 25, false, false, false),
  ('00000000-0000-0000-0000-000000000102', 'Admin', 27, false, false, false),
  ('00000000-0000-0000-0000-000000000103', 'PrivateUser', 26, true, false, false),
  ('00000000-0000-0000-0000-000000000104', 'BlockedUser', 28, false, false, false)
ON CONFLICT (id) DO UPDATE SET
  first_name = EXCLUDED.first_name,
  age = EXCLUDED.age,
  is_private = EXCLUDED.is_private,
  is_suspended = EXCLUDED.is_suspended,
  is_incognito = EXCLUDED.is_incognito;

-- Block fixture matching public.explore_user_controls (user_id, target_user_id, control)
INSERT INTO public.explore_user_controls (user_id, target_user_id, control)
VALUES (
  '00000000-0000-0000-0000-000000000101',
  '00000000-0000-0000-0000-000000000104',
  'block'
)
ON CONFLICT (user_id, target_user_id, control) DO NOTHING;

-- Parent community & admin membership fixtures using valid UUIDs
INSERT INTO public.communities (id, name, category, description, requires_approval, created_by)
VALUES (
  '00000000-0000-0000-0000-000000000201'::uuid,
  'Batch 2 Test Circle',
  'Social',
  'Isolated test circle for pgTAP authorization',
  true,
  '00000000-0000-0000-0000-000000000102'::uuid
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.community_members (community_id, user_id, role, status)
VALUES (
  '00000000-0000-0000-0000-000000000201'::uuid,
  '00000000-0000-0000-0000-000000000102'::uuid,
  'admin',
  'active'
)
ON CONFLICT (community_id, user_id) DO UPDATE SET
  role = EXCLUDED.role,
  status = EXCLUDED.status;

-- 1. Applicant cannot INSERT pre-accepted join request
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);

SELECT throws_ok(
  $$INSERT INTO public.community_join_requests (community_id, user_id, request_type, status)
    VALUES ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000101'::uuid, 'application', 'accepted')$$,
  '42501',
  NULL,
  'Applicant cannot insert pre-accepted join request'
);

-- 2. Applicant can INSERT pending join request
SELECT lives_ok(
  $$INSERT INTO public.community_join_requests (community_id, user_id, request_type, status)
    VALUES ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000101'::uuid, 'application', 'pending')$$,
  'Applicant can insert pending join request'
);

-- 3. Applicant cannot UPDATE their own request (self-approval or status manipulation blocked)
SELECT is_empty(
  $$UPDATE public.community_join_requests
    SET status = 'accepted'
    WHERE community_id = '00000000-0000-0000-0000-000000000201'::uuid
      AND user_id = '00000000-0000-0000-0000-000000000101'::uuid
    RETURNING id$$,
  'Applicant cannot self-approve join request'
);

-- 4. Community admin CAN approve join request
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
SELECT lives_ok(
  $$UPDATE public.community_join_requests
    SET status = 'accepted'
    WHERE community_id = '00000000-0000-0000-0000-000000000201'::uuid
      AND user_id = '00000000-0000-0000-0000-000000000101'::uuid$$,
  'Community admin can approve join request'
);

-- 5. Blocked user follow attempt fails
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000104', true);
SELECT throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES ('00000000-0000-0000-0000-000000000104'::uuid, '00000000-0000-0000-0000-000000000101')$$,
  '42501',
  NULL,
  'Blocked user cannot follow blocker'
);

-- 6. Direct follow of private profile without accepted request fails
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT throws_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES ('00000000-0000-0000-0000-000000000101'::uuid, '00000000-0000-0000-0000-000000000103')$$,
  '42501',
  NULL,
  'Cannot directly follow private profile without accepted request'
);

-- 7. Public non-blocked follow succeeds
SELECT lives_ok(
  $$INSERT INTO public.user_follows (follower_id, target_id)
    VALUES ('00000000-0000-0000-0000-000000000101'::uuid, '00000000-0000-0000-0000-000000000102')$$,
  'User can follow public non-blocked user'
);

-- 8. UPDATE on user_follows is denied
SELECT throws_ok(
  $$UPDATE public.user_follows
    SET target_id = '00000000-0000-0000-0000-000000000103'
    WHERE follower_id = '00000000-0000-0000-0000-000000000101'::uuid$$,
  '42501',
  NULL,
  'UPDATE on user_follows is revoked'
);

-- 9. SELECT and DELETE own follow succeed
SELECT is(
  (SELECT count(*)::int FROM public.user_follows
   WHERE follower_id = '00000000-0000-0000-0000-000000000101'::uuid
     AND target_id = '00000000-0000-0000-0000-000000000102'),
  1,
  'User can read own follow row'
);

SELECT lives_ok(
  $$DELETE FROM public.user_follows
    WHERE follower_id = '00000000-0000-0000-0000-000000000101'::uuid
      AND target_id = '00000000-0000-0000-0000-000000000102'$$,
  'User can delete own follow row'
);

-- 10. Messaging authorization returns false for blocked users
SELECT is(
  public.vyom_can_message_user_v1('00000000-0000-0000-0000-000000000104'::uuid),
  false,
  'Blocked user cannot be messaged'
);

-- 11. Nearby profiles excludes blocked user and private profiles
RESET ROLE;
INSERT INTO public.vyom_user_locations (user_id, latitude, longitude)
VALUES
  ('00000000-0000-0000-0000-000000000101', 28.6139, 77.2090),
  ('00000000-0000-0000-0000-000000000103', 28.6140, 77.2090),
  ('00000000-0000-0000-0000-000000000104', 28.6140, 77.2091)
ON CONFLICT (user_id) DO UPDATE SET latitude = EXCLUDED.latitude, longitude = EXCLUDED.longitude;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (SELECT count(*)::int FROM public.nearby_profiles_v1(50, 50) np
   WHERE (np.profile->>'id') IN (
     '00000000-0000-0000-0000-000000000103',
     '00000000-0000-0000-0000-000000000104'
   )),
  0,
  'nearby_profiles_v1 excludes blocked and private users'
);

-- 12..14. P1-09: photos bucket DELETE (owner allowed, non-owner denied, anon denied)
RESET ROLE;
INSERT INTO storage.buckets (id, name, public)
VALUES ('photos', 'photos', false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO storage.objects (bucket_id, name, owner, metadata)
VALUES (
  'photos',
  '00000000-0000-0000-0000-000000000101/batch_a_owner.jpg',
  '00000000-0000-0000-0000-000000000101'::uuid,
  '{"mimetype":"image/jpeg"}'::jsonb
)
ON CONFLICT DO NOTHING;

SET LOCAL ROLE anon;
SELECT is_empty(
  $$DELETE FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000101/batch_a_owner.jpg'
    RETURNING id$$,
  'Anonymous user cannot delete from photos bucket'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
SELECT is_empty(
  $$DELETE FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000101/batch_a_owner.jpg'
    RETURNING id$$,
  'Non-owner cannot delete another user photo in photos bucket'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (WITH deleted AS (
    DELETE FROM storage.objects
    WHERE bucket_id = 'photos'
      AND name = '00000000-0000-0000-0000-000000000101/batch_a_owner.jpg'
    RETURNING id
  ) SELECT count(*)::int FROM deleted),
  1,
  'Owner can delete own photo in photos bucket'
);

-- 15..18. RLS-02: community_messages active membership enforcement
RESET ROLE;
INSERT INTO public.community_members (community_id, user_id, role, status)
VALUES
  ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000101'::uuid, 'member', 'pending'),
  ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000103'::uuid, 'member', 'banned')
ON CONFLICT (community_id, user_id) DO UPDATE SET status = EXCLUDED.status;

INSERT INTO public.community_messages (community_id, sender_id, sender_name, content)
VALUES (
  '00000000-0000-0000-0000-000000000201'::uuid,
  '00000000-0000-0000-0000-000000000102'::uuid,
  'Admin',
  'Active circle message'
);

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (SELECT count(*)::int FROM public.community_messages
   WHERE community_id = '00000000-0000-0000-0000-000000000201'::uuid),
  0,
  'Pending community member cannot read community_messages'
);

SELECT throws_ok(
  $$INSERT INTO public.community_messages (community_id, sender_id, sender_name, content)
    VALUES ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000101'::uuid, 'Pending', 'Should fail')$$,
  '42501',
  NULL,
  'Pending community member cannot post community_messages'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000103', true);
SELECT throws_ok(
  $$INSERT INTO public.community_messages (community_id, sender_id, sender_name, content)
    VALUES ('00000000-0000-0000-0000-000000000201'::uuid, '00000000-0000-0000-0000-000000000103'::uuid, 'Banned', 'Should fail')$$,
  '42501',
  NULL,
  'Banned community member cannot post community_messages'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
SELECT is(
  (SELECT count(*)::int FROM public.community_messages
   WHERE community_id = '00000000-0000-0000-0000-000000000201'::uuid),
  1,
  'Active community member can read community_messages'
);

-- 19..22. RLS-03: stories privacy, incognito, suspended, blocked, expired
RESET ROLE;
INSERT INTO public.stories (id, user_id, media_url, media_type, caption, expires_at)
VALUES
  ('00000000-0000-0000-0000-000000000301'::uuid, '00000000-0000-0000-0000-000000000102'::uuid, 'https://example.invalid/public.jpg', 'image', 'Public', pg_catalog.now() + interval '1 hour'),
  ('00000000-0000-0000-0000-000000000302'::uuid, '00000000-0000-0000-0000-000000000103'::uuid, 'https://example.invalid/private.jpg', 'image', 'Private', pg_catalog.now() + interval '1 hour'),
  ('00000000-0000-0000-0000-000000000303'::uuid, '00000000-0000-0000-0000-000000000104'::uuid, 'https://example.invalid/blocked.jpg', 'image', 'Blocked', pg_catalog.now() + interval '1 hour'),
  ('00000000-0000-0000-0000-000000000304'::uuid, '00000000-0000-0000-0000-000000000102'::uuid, 'https://example.invalid/expired.jpg', 'image', 'Expired', pg_catalog.now() - interval '1 hour')
ON CONFLICT (id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (SELECT count(*)::int FROM public.stories
   WHERE id = '00000000-0000-0000-0000-000000000301'::uuid),
  1,
  'Public active story is visible'
);
SELECT is(
  (SELECT count(*)::int FROM public.stories
   WHERE id = '00000000-0000-0000-0000-000000000302'::uuid),
  0,
  'Private non-follower story is hidden'
);
SELECT is(
  (SELECT count(*)::int FROM public.stories
   WHERE id IN (
     '00000000-0000-0000-0000-000000000303'::uuid,
     '00000000-0000-0000-0000-000000000304'::uuid
   )),
  0,
  'Blocked and expired stories are hidden'
);

RESET ROLE;
UPDATE public.profiles SET is_suspended = true WHERE id = '00000000-0000-0000-0000-000000000102'::uuid;
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (SELECT count(*)::int FROM public.stories
   WHERE id = '00000000-0000-0000-0000-000000000301'::uuid),
  0,
  'Suspended author story is hidden'
);
RESET ROLE;
UPDATE public.profiles SET is_suspended = false WHERE id = '00000000-0000-0000-0000-000000000102'::uuid;

-- 23..25. RLS-04: chat-media storage SELECT block enforcement
INSERT INTO public.conversations (id, participant_a, participant_b)
VALUES
  ('conv-batch-a-allowed', '00000000-0000-0000-0000-000000000101'::uuid, '00000000-0000-0000-0000-000000000102'::uuid),
  ('conv-batch-a-blocked', '00000000-0000-0000-0000-000000000101'::uuid, '00000000-0000-0000-0000-000000000104'::uuid)
ON CONFLICT (id) DO NOTHING;

INSERT INTO storage.objects (bucket_id, name, owner, metadata)
VALUES
  ('chat-media', 'chat/conv-batch-a-allowed/00000000-0000-0000-0000-000000000102/ok.jpg', '00000000-0000-0000-0000-000000000102'::uuid, '{"mimetype":"image/jpeg"}'::jsonb),
  ('chat-media', 'chat/conv-batch-a-blocked/00000000-0000-0000-0000-000000000104/blocked.jpg', '00000000-0000-0000-0000-000000000104'::uuid, '{"mimetype":"image/jpeg"}'::jsonb)
ON CONFLICT DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT is(
  (SELECT count(*)::int FROM storage.objects
   WHERE bucket_id = 'chat-media'
     AND name = 'chat/conv-batch-a-allowed/00000000-0000-0000-0000-000000000102/ok.jpg'),
  1,
  'Allowed conversation participant can read chat-media'
);
SELECT is(
  (SELECT count(*)::int FROM storage.objects
   WHERE bucket_id = 'chat-media'
     AND name = 'chat/conv-batch-a-blocked/00000000-0000-0000-0000-000000000104/blocked.jpg'),
  0,
  'Blocked conversation participant cannot read chat-media'
);
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000103', true);
SELECT is(
  (SELECT count(*)::int FROM storage.objects
   WHERE bucket_id = 'chat-media'
     AND name = 'chat/conv-batch-a-allowed/00000000-0000-0000-0000-000000000102/ok.jpg'),
  0,
  'Non-participant cannot read chat-media'
);

SELECT * FROM finish();
ROLLBACK;

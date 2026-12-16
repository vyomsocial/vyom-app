BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT plan(14);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'authenticated', 'authenticated',
   'vyom-post-public-author@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
   '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000102', 'authenticated', 'authenticated',
   'vyom-post-circle-member@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
   '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000103', 'authenticated', 'authenticated',
   'vyom-post-outsider@example.invalid', '', pg_catalog.now(), '{}'::jsonb,
   '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, first_name, age, is_private, is_suspended, is_incognito)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'PublicAuthor', 25, false, false, false),
  ('00000000-0000-0000-0000-000000000102', 'CircleMember', 26, false, false, false),
  ('00000000-0000-0000-0000-000000000103', 'Outsider', 27, false, false, false)
ON CONFLICT (id) DO UPDATE SET
  is_suspended = false,
  is_incognito = false;

INSERT INTO public.communities (id, name, category, description, requires_approval, created_by)
VALUES (
  '00000000-0000-0000-0000-000000000201'::uuid,
  'Post visibility test Circle', 'Social', 'pgTAP visibility fixture', false,
  '00000000-0000-0000-0000-000000000102'::uuid
)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.community_members (community_id, user_id, role, status)
VALUES (
  '00000000-0000-0000-0000-000000000201'::uuid,
  '00000000-0000-0000-0000-000000000102'::uuid,
  'admin', 'active'
)
ON CONFLICT (community_id, user_id) DO UPDATE SET status = 'active';

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);

SELECT lives_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000101'::uuid, 'PublicAuthor', NULL,
       'public', 'Explore', 'public-fixture', 'Public post', 'conversation', ARRAY[]::text[])$$,
  'A non-Circle member can create a public Explore post'
);

SELECT lives_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags, is_private)
    VALUES
      ('00000000-0000-0000-0000-000000000101'::uuid, 'PublicAuthor', NULL,
       'public', 'Explore', 'private-fixture', 'Private public-scope post',
       'conversation', ARRAY[]::text[], true)$$,
  'A public-scope post can retain the separate private flag'
);

SELECT is(
  (SELECT count(*)::int FROM public.community_posts
   WHERE title = 'public-fixture' AND community_id IS NULL
     AND visibility = 'public' AND is_private = false),
  1,
  'Public post is visible without Circle membership'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
SELECT lives_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000102'::uuid, 'CircleMember',
       '00000000-0000-0000-0000-000000000201'::uuid, 'circle',
       'Post visibility test Circle', 'circle-fixture', 'Circle post',
       'conversation', ARRAY[]::text[])$$,
  'An active Circle member can create a Circle post'
);

SELECT is(
  (SELECT count(*)::int FROM public.community_posts
   WHERE title = 'circle-fixture' AND community_id IS NOT NULL
     AND visibility = 'circle'),
  1,
  'Circle member can read permitted Circle content'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000103', true);
SELECT is(
  (SELECT count(*)::int FROM public.community_posts
   WHERE title = 'circle-fixture'),
  0,
  'Non-member cannot read Circle content'
);
SELECT is(
  (SELECT count(*)::int FROM public.community_posts
   WHERE community_id IS NULL AND visibility = 'public' AND is_private = false
     AND title IN ('public-fixture', 'private-fixture', 'circle-fixture', 'outsider-public')),
  2,
  'Explore eligibility excludes Circle and private posts'
);

SELECT throws_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000103'::uuid, 'Outsider',
       '00000000-0000-0000-0000-000000000201'::uuid, 'circle',
       'Post visibility test Circle', 'outsider-circle', 'Denied',
       'conversation', ARRAY[]::text[])$$,
  '42501', NULL,
  'Non-member cannot create a Circle post'
);

SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000102', true);
SELECT throws_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000102'::uuid, 'CircleMember',
       '00000000-0000-0000-0000-000000000201'::uuid, 'public',
       'Explore', 'invalid-public-circle', 'Denied', 'conversation', ARRAY[]::text[])$$,
  '42501', NULL,
  'Public visibility cannot be paired with a Circle ID'
);
SELECT set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000101', true);
SELECT throws_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000101'::uuid, 'PublicAuthor', NULL,
       'circle', 'Explore', 'invalid-circle-public', 'Denied',
       'conversation', ARRAY[]::text[])$$,
  '42501', NULL,
  'Circle visibility cannot be used without a Circle ID'
);

SELECT lives_ok(
  $$INSERT INTO public.community_posts
      (user_id, author_name, community_id, visibility, circle_name,
       title, content, post_type, tags)
    VALUES
      ('00000000-0000-0000-0000-000000000103'::uuid, 'Outsider', NULL,
       'public', 'Explore', 'outsider-public', 'Owned post',
       'conversation', ARRAY[]::text[])$$,
  'Outsider can create their own public post'
);
SELECT throws_ok(
  $$UPDATE public.community_posts
    SET community_id = '00000000-0000-0000-0000-000000000201'::uuid,
        visibility = 'circle'
    WHERE title = 'outsider-public'$$,
  '42501', NULL,
  'Non-member cannot change their public post into a Circle post'
);

SELECT is(
  (WITH updated AS (
     UPDATE public.community_posts SET content = 'Edited by author'
     WHERE title = 'public-fixture' RETURNING id
   ) SELECT count(*)::int FROM updated),
  1,
  'Author can perform an existing permitted post update'
);
SELECT is(
  (WITH deleted AS (
     DELETE FROM public.community_posts WHERE title = 'public-fixture'
     RETURNING id
   ) SELECT count(*)::int FROM deleted),
  1,
  'Author can perform an existing permitted post delete'
);

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

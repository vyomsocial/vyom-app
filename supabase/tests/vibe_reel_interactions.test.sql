BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(5);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'authenticated',
   'authenticated', 'vibe-reel-owner@example.invalid', '', pg_catalog.now(),
   '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000102', 'authenticated',
   'authenticated', 'vibe-reel-viewer@example.invalid', '', pg_catalog.now(),
   '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (
  id, first_name, age, date_of_birth_private, is_private, is_suspended,
  is_incognito
)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'ReelOwner', 30,
   (current_date - interval '30 years')::date, false, false, false),
  ('00000000-0000-0000-0000-000000000102', 'ReelViewer', 29,
   (current_date - interval '29 years')::date, false, false, false)
ON CONFLICT (id) DO UPDATE SET
  date_of_birth_private = EXCLUDED.date_of_birth_private,
  is_private = false,
  is_suspended = false,
  is_incognito = false;

INSERT INTO public.media_assets (
  id, owner_id, purpose, object_key, content_type, byte_size,
  idempotency_key, status
)
VALUES (
  '00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000101',
  'reel',
  'users/00000000-0000-0000-0000-000000000101/reel/00000000-0000-0000-0000-000000000201.mp4',
  'video/mp4',
  1024,
  '00000000-0000-0000-0000-000000000202',
  'ready'
)
ON CONFLICT (id) DO UPDATE SET status = 'ready';

INSERT INTO public.vyom_reels (
  id, user_id, video_url, prompt, audio_track
)
VALUES (
  '00000000-0000-0000-0000-000000000203',
  '00000000-0000-0000-0000-000000000101',
  'r2://00000000-0000-0000-0000-000000000101/00000000-0000-0000-0000-000000000201',
  'Test Vibe',
  'Original Sound'
)
ON CONFLICT (id) DO UPDATE SET
  video_url = EXCLUDED.video_url,
  prompt = EXCLUDED.prompt,
  audio_track = EXCLUDED.audio_track;

SET LOCAL ROLE authenticated;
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
  (public.toggle_vyom_reel_like_v1(
    '00000000-0000-0000-0000-000000000203',
    true
  )->>'likes_count')::integer,
  1,
  'liking a reel persists and updates its aggregate count'
);

SELECT extensions.lives_ok(
  $$SELECT public.create_vyom_reel_comment_v1(
    '00000000-0000-0000-0000-000000000203',
    'A Vibe response'
  )$$,
  'an authorized viewer can comment on a readable reel'
);

SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.fetch_vyom_reel_comments_v1(
      '00000000-0000-0000-0000-000000000203'
    )
  ),
  1,
  'the saved reel comment is returned to an authorized viewer'
);

SELECT extensions.is(
  (public.toggle_vyom_reel_like_v1(
    '00000000-0000-0000-0000-000000000203',
    false
  )->>'likes_count')::integer,
  0,
  'unliking a reel removes the persisted like and decrements its count'
);

SELECT extensions.is(
  (
    SELECT comments_count
    FROM public.vyom_reels
    WHERE id = '00000000-0000-0000-0000-000000000203'
  ),
  1,
  'the reel comment aggregate is updated'
);

RESET ROLE;
SELECT * FROM extensions.finish();
ROLLBACK;

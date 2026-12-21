BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT extensions.plan(4);

INSERT INTO auth.users (id, email) VALUES
  ('20000000-0000-4000-8000-000000000001', 'adult1@example.test'),
  ('20000000-0000-4000-8000-000000000002', 'adult2@example.test')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, full_name, first_name, age, profile_type, profile_field_sources, is_suspended, is_incognito)
VALUES
  ('20000000-0000-4000-8000-000000000001', 'Adult One', 'Adult', 25, 'real_user', '{"age":"USER PROVIDED"}'::jsonb, false, false),
  ('20000000-0000-4000-8000-000000000002', 'Adult Two', 'Adult', 26, 'real_user', '{"age":"USER PROVIDED"}'::jsonb, false, false)
ON CONFLICT (id) DO UPDATE SET
  age = EXCLUDED.age,
  profile_type = EXCLUDED.profile_type,
  profile_field_sources = EXCLUDED.profile_field_sources;

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '20000000-0000-4000-8000-000000000001', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"20000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

-- 1. verify_my_dob_v2 + UPDATE user_profiles succeeds (Signup Step 3 & Edit Profile)
SELECT extensions.ok(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '25 years')::date, NULL) ->> 'eligible')::boolean,
  'verify_my_dob_v2 verifies adult DOB'
);

UPDATE public.user_profiles
SET display_name = 'Updated Adult One', bio = 'Saved bio'
WHERE user_id = '20000000-0000-4000-8000-000000000001';

SELECT extensions.is(
  (SELECT display_name FROM public.user_profiles WHERE user_id = '20000000-0000-4000-8000-000000000001'),
  'Updated Adult One',
  'Updating user_profiles after DOB verification succeeds'
);

-- 2. Second adult can read community post media & reel media via helper RPCs
RESET ROLE;
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
INSERT INTO public.user_profiles (user_id, display_name, date_of_birth_private, age_verification_status, account_eligibility, age_tier, teen_mode_enabled)
VALUES ('20000000-0000-4000-8000-000000000002', 'Adult Two', ((CURRENT_DATE - interval '26 years')::date::timestamp AT TIME ZONE 'UTC'), 'age_verified', 'eligible_adult', 'adult_18_plus', false)
ON CONFLICT (user_id) DO NOTHING;
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

INSERT INTO public.media_assets (id, owner_id, purpose, object_key, bucket_name, content_type, byte_size, idempotency_key, status)
VALUES
  ('30000000-0000-4000-8000-000000000001', '20000000-0000-4000-8000-000000000001', 'community_post', 'users/20000000-0000-4000-8000-000000000001/community_post/1.jpg', 'vyom-private-media', 'image/jpeg', 1234, '30000000-0000-4000-8000-000000000001', 'ready'),
  ('30000000-0000-4000-8000-000000000002', '20000000-0000-4000-8000-000000000001', 'reel', 'users/20000000-0000-4000-8000-000000000001/reel/2.mp4', 'vyom-private-media', 'video/mp4', 5678, '30000000-0000-4000-8000-000000000002', 'ready');

INSERT INTO public.community_posts (user_id, circle_name, title, content, visibility, moderation_status, media_object_key, media_type)
VALUES ('20000000-0000-4000-8000-000000000001', 'Explore', 'Photo Post', 'Hello Explore', 'public', 'published', 'r2://20000000-0000-4000-8000-000000000001/30000000-0000-4000-8000-000000000001', 'image');

INSERT INTO public.vyom_reels (user_id, object_key, caption, status)
VALUES ('20000000-0000-4000-8000-000000000001', 'r2://20000000-0000-4000-8000-000000000001/30000000-0000-4000-8000-000000000002', 'Vibe', 'published');

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '20000000-0000-4000-8000-000000000002', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"20000000-0000-4000-8000-000000000002","role":"authenticated"}', true);

SELECT extensions.is(
  public.vyom_can_read_community_post_media_v1('30000000-0000-4000-8000-000000000001'::uuid),
  true,
  'Second adult can read published Explore post media'
);

SELECT extensions.is(
  public.vyom_can_read_media_asset_v1('30000000-0000-4000-8000-000000000002'::uuid),
  true,
  'Second adult can read published Vibe reel media'
);

SELECT * FROM extensions.finish();
ROLLBACK;

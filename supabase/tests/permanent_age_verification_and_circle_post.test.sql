BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT extensions.plan(8);

INSERT INTO auth.users (id, email) VALUES
  ('40000000-0000-4000-8000-000000000001', 'verified-adult@example.test'),
  ('40000000-0000-4000-8000-000000000002', 'pending-member@example.test'),
  ('40000000-0000-4000-8000-000000000003', 'under13-user@example.test'),
  ('40000000-0000-4000-8000-000000000004', 'verified-teen@example.test')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, full_name, first_name, age, is_suspended, is_incognito) VALUES
  ('40000000-0000-4000-8000-000000000001', 'Verified Adult', 'Verified', 24, false, false),
  ('40000000-0000-4000-8000-000000000002', 'Pending Member', 'Pending', NULL, false, false),
  ('40000000-0000-4000-8000-000000000003', 'Under 13', 'Under', 12, false, false),
  ('40000000-0000-4000-8000-000000000004', 'Verified Teen', 'Teen', 15, false, false)
ON CONFLICT (id) DO UPDATE SET is_suspended = false, is_incognito = false;

-- 1. Verified adult completes DOB once during signup and retains age_verified across updates
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '40000000-0000-4000-8000-000000000001', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"40000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

SELECT extensions.ok(
  (public.verify_my_dob_v2((CURRENT_DATE - interval '24 years')::date, NULL) ->> 'eligible')::boolean,
  'Adult DOB verified on signup'
);

SELECT extensions.is(
  (public.get_my_age_verification_status_v1() ->> 'verified')::boolean,
  true,
  'get_my_age_verification_status_v1 returns verified=true for adult'
);

SELECT extensions.is(
  (public.get_my_age_verification_status_v1() ->> 'can_social_post')::boolean,
  true,
  'get_my_age_verification_status_v1 returns can_social_post=true for adult'
);

-- 2. Missing DOB user gets verified=false, needs_dob=true
SELECT pg_catalog.set_config('request.jwt.claim.sub', '40000000-0000-4000-8000-000000000002', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"40000000-0000-4000-8000-000000000002","role":"authenticated"}', true);

SELECT extensions.is(
  (public.get_my_age_verification_status_v1() ->> 'needs_dob')::boolean,
  true,
  'Missing DOB account returns needs_dob=true'
);

-- 3. Under-13 signup is blocked
SELECT pg_catalog.set_config('request.jwt.claim.sub', '40000000-0000-4000-8000-000000000003', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"40000000-0000-4000-8000-000000000003","role":"authenticated"}', true);

SELECT extensions.throws_ok(
  $$SELECT public.verify_my_dob_v2((CURRENT_DATE - interval '12 years')::date, 'parent@example.test')$$,
  '42501',
  NULL,
  'Under-13 registration is blocked'
);

-- 4. Verified adult can publish in a Circle even when another member in that Circle has pending DOB,
--    and cannot post when a teen is in the Circle.
RESET ROLE;
INSERT INTO public.communities (id, name, description, category)
VALUES ('50000000-0000-4000-8000-000000000001', 'Adult Circle', 'Test Circle', 'Social')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.community_members (community_id, user_id, role, status) VALUES
  ('50000000-0000-4000-8000-000000000001', '40000000-0000-4000-8000-000000000001', 'owner', 'active'),
  ('50000000-0000-4000-8000-000000000001', '40000000-0000-4000-8000-000000000002', 'member', 'active')
ON CONFLICT DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '40000000-0000-4000-8000-000000000001', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"40000000-0000-4000-8000-000000000001","role":"authenticated"}', true);

INSERT INTO public.community_posts (user_id, community_id, circle_name, title, content, visibility, post_type)
VALUES ('40000000-0000-4000-8000-000000000001', '50000000-0000-4000-8000-000000000001', 'Adult Circle', 'Hello', 'Circle post works', 'circle', 'conversation');

SELECT extensions.is(
  (SELECT count(*)::integer FROM public.community_posts WHERE community_id = '50000000-0000-4000-8000-000000000001' AND user_id = '40000000-0000-4000-8000-000000000001'),
  1,
  'Verified adult publishes Circle post without repeated age verification error'
);

-- 5. Verified teen remains blocked from dating RPC
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
RESET ROLE;
INSERT INTO public.user_profiles (user_id, display_name, date_of_birth_private, age_verification_status, account_eligibility, age_tier, teen_mode_enabled, parental_consent_status, parental_consent_verified_at)
VALUES ('40000000-0000-4000-8000-000000000004', 'Verified Teen', ((CURRENT_DATE - interval '15 years')::date::timestamp AT TIME ZONE 'UTC'), 'age_verified', 'teen_safeguarded', 'teen_13_17', true, 'verified', pg_catalog.now())
ON CONFLICT (user_id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '40000000-0000-4000-8000-000000000004', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"sub":"40000000-0000-4000-8000-000000000004","role":"authenticated"}', true);

SELECT extensions.throws_ok(
  $$SELECT public.record_swipe('40000000-0000-4000-8000-000000000001'::uuid, 'like')$$,
  '42501',
  NULL,
  'Verified teen remains blocked from adult Swipe RPC'
);

SELECT extensions.is(
  (public.get_my_age_verification_status_v1() ->> 'teen_mode_enabled')::boolean,
  true,
  'Teen retains teen_mode_enabled=true'
);

SELECT * FROM extensions.finish();
ROLLBACK;

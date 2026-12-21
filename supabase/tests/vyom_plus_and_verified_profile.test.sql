BEGIN;
SELECT plan(8);

-- Setup adult Pro user, adult Essential user, and admin reviewer
INSERT INTO auth.users (id, email)
VALUES
  ('11111111-1111-4111-8111-111111111101', 'pro@vyom.test'),
  ('11111111-1111-4111-8111-111111111102', 'essential@vyom.test'),
  ('11111111-1111-4111-8111-111111111103', 'admin@vyom.test')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (id, full_name, age, is_verified, is_suspended)
VALUES
  ('11111111-1111-4111-8111-111111111101', 'Pro Adult', 25, false, false),
  ('11111111-1111-4111-8111-111111111102', 'Essential Adult', 24, false, false),
  ('11111111-1111-4111-8111-111111111103', 'Admin Reviewer', 30, true, false)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth, date_of_birth_private, age_tier, account_eligibility, age_verification_status, teen_mode_enabled)
VALUES
  ('11111111-1111-4111-8111-111111111101', '2001-01-01', '2001-01-01', 'adult_18_plus', 'eligible_adult', 'age_verified', false),
  ('11111111-1111-4111-8111-111111111102', '2002-01-01', '2002-01-01', 'adult_18_plus', 'eligible_adult', 'age_verified', false),
  ('11111111-1111-4111-8111-111111111103', '1996-01-01', '1996-01-01', 'adult_18_plus', 'eligible_adult', 'age_verified', false)
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO public.admin_users (user_id)
VALUES ('11111111-1111-4111-8111-111111111103')
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO public.admin_role_assignments (user_id, role)
VALUES ('11111111-1111-4111-8111-111111111103', 'VERIFICATION_REVIEWER')
ON CONFLICT (user_id) DO NOTHING;

-- 1. Record Pro 7-day trial purchase as service_role
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SET LOCAL role = 'service_role';
SELECT is(
  (public.vyom_record_play_purchase_v1(
    '11111111-1111-4111-8111-111111111101',
    'vyom_premium',
    repeat('a', 64),
    'active',
    'GPA.pro-trial-1',
    now() + interval '7 days',
    true,
    1,
    'pro-499',
    'free-trial-7d',
    true,
    now(),
    now() + interval '7 days'
  )) ->> 'tier',
  'pro',
  'pro-499 maps to tier=pro'
);

SELECT is(
  (SELECT has_used_trial FROM public.user_entitlements WHERE user_id = '11111111-1111-4111-8111-111111111101'),
  true,
  'trial history marks has_used_trial=true'
);

-- 2. Idempotent monthly benefit grant: calling again with same order_id does not double-grant boosts
SELECT public.vyom_record_play_purchase_v1(
  '11111111-1111-4111-8111-111111111101',
  'vyom_premium',
  repeat('a', 64),
  'active',
  'GPA.pro-trial-1',
  now() + interval '7 days',
  true,
  1,
  'pro-499',
  'free-trial-7d',
  true,
  now(),
  now() + interval '7 days'
);
SELECT is(
  (SELECT profile_boost_credits FROM public.user_entitlements WHERE user_id = '11111111-1111-4111-8111-111111111101'),
  3,
  'Pro monthly boost credits granted idempotently once per order'
);

-- 3. Record Essential subscription
SELECT public.vyom_record_play_purchase_v1(
  '11111111-1111-4111-8111-111111111102',
  'vyom_premium',
  repeat('b', 64),
  'active',
  'GPA.ess-1',
  now() + interval '30 days',
  true,
  1,
  'essential-149',
  NULL,
  false,
  NULL,
  NULL
);

-- Private media assets for verification
RESET ROLE;
INSERT INTO public.media_assets (id, owner_id, purpose, bucket_name, object_key, content_type, byte_size, status)
VALUES
  ('22222222-2222-4222-8222-222222222201', '11111111-1111-4111-8111-111111111101', 'verification', 'vyom-private-media', 'verification/pro/selfie.jpg', 'image/jpeg', 1200, 'ready'),
  ('22222222-2222-4222-8222-222222222202', '11111111-1111-4111-8111-111111111101', 'verification', 'vyom-private-media', 'verification/pro/id.jpg', 'image/jpeg', 1500, 'ready'),
  ('22222222-2222-4222-8222-222222222203', '11111111-1111-4111-8111-111111111102', 'verification', 'vyom-private-media', 'verification/ess/selfie.jpg', 'image/jpeg', 1200, 'ready'),
  ('22222222-2222-4222-8222-222222222204', '11111111-1111-4111-8111-111111111102', 'verification', 'vyom-private-media', 'verification/ess/id.jpg', 'image/jpeg', 1500, 'ready')
ON CONFLICT (id) DO NOTHING;

-- 4. Essential user is blocked server-side from submitting Verified Profile application
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111102', true);
SELECT set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111102","role":"authenticated"}', true);
SET LOCAL role = 'authenticated';
SELECT throws_ok(
  $$SELECT public.vyom_submit_identity_verification_v1('Essential User', 'passport', 'IN', 'r2://22222222-2222-4222-8222-222222222203', 'r2://22222222-2222-4222-8222-222222222204', true)$$,
  '42501',
  NULL,
  'Essential user cannot submit Verified Profile application'
);

-- 5. Pro user can submit, and badge is NOT auto-granted
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111101', true);
SELECT set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}', true);
SELECT is(
  (public.vyom_submit_identity_verification_v1(
    'Pro User', 'passport', 'IN',
    'r2://22222222-2222-4222-8222-222222222201',
    'r2://22222222-2222-4222-8222-222222222202',
    true
  )) ->> 'status',
  'submitted',
  'Pro user submits verification application into submitted state'
);
SELECT is(
  (SELECT is_verified FROM public.profiles WHERE id = '11111111-1111-4111-8111-111111111101'),
  false,
  'Verified badge is NOT auto-granted on submission'
);

-- 6. Non-admin cannot approve verification
RESET ROLE;
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111101', true);
SELECT set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111101","role":"authenticated"}', true);
SET LOCAL role = 'authenticated';
SELECT throws_ok(
  $$SELECT public.vyom_admin_review_identity_verification_v1((SELECT id FROM public.identity_verification_applications WHERE user_id = '11111111-1111-4111-8111-111111111101' LIMIT 1), 'approved')$$,
  '42501',
  NULL,
  'Non-admin user cannot review verification applications'
);

-- 7. Trust & Safety admin approves application and sets profiles.is_verified=true
RESET ROLE;
SELECT set_config('request.jwt.claim.role', 'authenticated', true);
SELECT set_config('request.jwt.claim.sub', '11111111-1111-4111-8111-111111111103', true);
SELECT set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111103","role":"authenticated"}', true);
SET LOCAL role = 'authenticated';
SELECT public.vyom_admin_review_identity_verification_v1(
  (SELECT id FROM public.identity_verification_applications WHERE user_id = '11111111-1111-4111-8111-111111111101' LIMIT 1),
  'approved',
  NULL,
  'ID and selfie matched'
);
RESET ROLE;
SELECT is(
  (SELECT is_verified FROM public.profiles WHERE id = '11111111-1111-4111-8111-111111111101'),
  true,
  'Admin approval grants profiles.is_verified=true'
);

SELECT * FROM finish();
ROLLBACK;

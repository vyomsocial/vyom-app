BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000911', 'authenticated', 'authenticated',
   'swipe-a@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000912', 'authenticated', 'authenticated',
   'swipe-b@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000913', 'authenticated', 'authenticated',
   'swipe-c@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000914', 'authenticated', 'authenticated',
   'swipe-d@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000915', 'authenticated', 'authenticated',
   'swipe-e@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000916', 'authenticated', 'authenticated',
   'swipe-teen@example.invalid', '', pg_catalog.now(), '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (
  user_id, display_name, date_of_birth_private, gender,
  age_verification_status, account_eligibility, city, bio
)
VALUES
  ('00000000-0000-0000-0000-000000000911', 'Swipe A',
   ((CURRENT_DATE - interval '25 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult', 'Pune', 'A public dating bio.'),
  ('00000000-0000-0000-0000-000000000912', 'Swipe B',
   ((CURRENT_DATE - interval '27 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'eligible_adult', 'Pune', 'A public dating bio.'),
  ('00000000-0000-0000-0000-000000000913', 'Swipe C',
   ((CURRENT_DATE - interval '29 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult', 'Mumbai', 'A public dating bio.'),
  ('00000000-0000-0000-0000-000000000914', 'Swipe D',
   ((CURRENT_DATE - interval '31 years')::date::timestamp AT TIME ZONE 'UTC'),
   'man', 'age_verified', 'eligible_adult', 'Delhi', 'A public dating bio.'),
  ('00000000-0000-0000-0000-000000000915', 'Swipe E',
   ((CURRENT_DATE - interval '30 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_verified', 'eligible_adult', 'Jaipur', 'A public dating bio.'),
  ('00000000-0000-0000-0000-000000000916', 'Swipe teen',
   ((CURRENT_DATE - interval '16 years')::date::timestamp AT TIME ZONE 'UTC'),
   'woman', 'age_restricted', 'restricted_minor', 'Pune', 'Not in Swipe.')
ON CONFLICT (user_id) DO UPDATE
SET display_name = EXCLUDED.display_name,
    date_of_birth_private = EXCLUDED.date_of_birth_private,
    gender = EXCLUDED.gender,
    age_verification_status = EXCLUDED.age_verification_status,
    account_eligibility = EXCLUDED.account_eligibility;

INSERT INTO public.profiles (id, age, is_private, is_incognito, mobile_number)
VALUES
  ('00000000-0000-0000-0000-000000000911', 25, false, false, '+10000000001'),
  ('00000000-0000-0000-0000-000000000912', 27, false, false, '+10000000002'),
  ('00000000-0000-0000-0000-000000000913', 29, false, false, '+10000000003'),
  ('00000000-0000-0000-0000-000000000914', 31, false, false, '+10000000004'),
  ('00000000-0000-0000-0000-000000000915', 30, false, false, '+10000000005'),
  ('00000000-0000-0000-0000-000000000916', 16, false, false, '+10000000006')
ON CONFLICT (id) DO UPDATE
SET age = EXCLUDED.age,
    is_private = EXCLUDED.is_private,
    is_incognito = EXCLUDED.is_incognito,
    mobile_number = EXCLUDED.mobile_number;

INSERT INTO public.profile_visibility (
  user_id, profile_visibility, photo_visibility, discoverability,
  age_visible, bio_visible, location_visible, approximate_distance,
  profession_visible, interests_visible, compatibility_visible
)
SELECT id, 'public', 'public', 'everyone', true, true, true, true,
       true, 'everyone', 'everyone'
FROM public.profiles
WHERE id IN (
  '00000000-0000-0000-0000-000000000911',
  '00000000-0000-0000-0000-000000000912',
  '00000000-0000-0000-0000-000000000913',
  '00000000-0000-0000-0000-000000000914',
  '00000000-0000-0000-0000-000000000915',
  '00000000-0000-0000-0000-000000000916'
)
ON CONFLICT (user_id) DO UPDATE
SET profile_visibility = EXCLUDED.profile_visibility,
    photo_visibility = EXCLUDED.photo_visibility,
    discoverability = EXCLUDED.discoverability,
    age_visible = EXCLUDED.age_visible,
    bio_visible = EXCLUDED.bio_visible,
    location_visible = EXCLUDED.location_visible,
    approximate_distance = EXCLUDED.approximate_distance;

UPDATE public.profile_visibility
SET photo_visibility = 'connections',
    age_visible = false,
    bio_visible = false,
    location_visible = false,
    profession_visible = false,
    interests_visible = 'connections',
    compatibility_visible = 'connections'
WHERE user_id = '00000000-0000-0000-0000-000000000914';

INSERT INTO public.social_preferences (user_id, dating_enabled)
SELECT id, id <> '00000000-0000-0000-0000-000000000916'::uuid
FROM public.profiles
WHERE id IN (
  '00000000-0000-0000-0000-000000000911',
  '00000000-0000-0000-0000-000000000912',
  '00000000-0000-0000-0000-000000000913',
  '00000000-0000-0000-0000-000000000914',
  '00000000-0000-0000-0000-000000000915',
  '00000000-0000-0000-0000-000000000916'
)
ON CONFLICT (user_id) DO UPDATE SET dating_enabled = EXCLUDED.dating_enabled;

INSERT INTO public.relationship_preferences (
  user_id, preferred_age_min, preferred_age_max, preferred_distance_km,
  preferred_genders
)
SELECT id, 18, 60, 200, '{}'::text[]
FROM public.profiles
WHERE id IN (
  '00000000-0000-0000-0000-000000000911',
  '00000000-0000-0000-0000-000000000912',
  '00000000-0000-0000-0000-000000000913',
  '00000000-0000-0000-0000-000000000914',
  '00000000-0000-0000-0000-000000000915'
)
ON CONFLICT (user_id) DO UPDATE
SET preferred_age_min = EXCLUDED.preferred_age_min,
    preferred_age_max = EXCLUDED.preferred_age_max,
    preferred_distance_km = EXCLUDED.preferred_distance_km,
    preferred_genders = EXCLUDED.preferred_genders;

SELECT extensions.plan(39);

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000911', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000911","role":"authenticated"}',
  true
);

SELECT extensions.ok(
  EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000914'
  ),
  'eligible public adult profiles are discoverable'
);

SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000911'
  ),
  'the current user is never recommended to themselves'
);

SELECT extensions.ok(
  NOT (
    (SELECT c.profile FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
     WHERE c.profile_id = '00000000-0000-0000-0000-000000000914')
    ?| ARRAY['mobile_number', 'email', 'phone', 'date_of_birth_private', 'latitude', 'longitude']
  ),
  'candidate cards omit private contact, DOB, and coordinate fields'
);

SELECT extensions.ok(
  NOT (
    (SELECT c.profile FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
     WHERE c.profile_id = '00000000-0000-0000-0000-000000000914')
    ?| ARRAY['photo_url', 'age', 'bio', 'city', 'profession', 'distance_km']
  ),
  'candidate cards respect photo, age, bio, profession, and location privacy'
);

WITH first_page AS (
  SELECT profile_id, created_at
  FROM public.vyom_swipe_candidates_v1(1, NULL, NULL)
), second_page AS (
  SELECT c.profile_id
  FROM first_page f
  CROSS JOIN LATERAL public.vyom_swipe_candidates_v1(
    1, f.created_at, f.profile_id
  ) c
)
SELECT extensions.ok(
  (SELECT pg_catalog.count(*) = 1 FROM first_page)
  AND (SELECT pg_catalog.count(*) = 1 FROM second_page)
  AND NOT EXISTS (
    SELECT 1 FROM first_page f JOIN second_page s USING (profile_id)
  ),
  'candidate pagination advances without repeating the prior profile'
);

UPDATE public.relationship_preferences
SET preferred_genders = ARRAY['Men']::text[]
WHERE user_id = '00000000-0000-0000-0000-000000000911';
SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000913'
  ),
  'candidate discovery respects the preferred gender filter'
);

UPDATE public.relationship_preferences
SET preferred_genders = ARRAY['Open to all genders']::text[]
WHERE user_id = '00000000-0000-0000-0000-000000000911';
SELECT extensions.ok(
  EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000913'
  ),
  'open-to-all preference does not filter other genders'
);

UPDATE public.relationship_preferences
SET preferred_age_max = 30
WHERE user_id = '00000000-0000-0000-0000-000000000911';
SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000914'
  ),
  'candidate discovery respects the preferred age range'
);
UPDATE public.relationship_preferences
SET preferred_genders = '{}'::text[],
    preferred_age_max = 60
WHERE user_id = '00000000-0000-0000-0000-000000000911';

SELECT extensions.ok(
  public.vyom_swipe_set_dating_enabled_v1(false),
  'an eligible adult can opt out of dating discovery'
);
SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000914'
  ),
  'dating opt-out immediately removes recommendations'
);
SELECT public.vyom_swipe_set_dating_enabled_v1(true);

SELECT extensions.is(
  public.vyom_swipe_record_v1(
    '00000000-0000-0000-0000-000000000914', 'pass'
  )->>'status',
  'pass',
  'left swipe persists a pass'
);

SELECT extensions.is(
  public.vyom_swipe_record_v1(
    '00000000-0000-0000-0000-000000000914', 'pass'
  )->>'status',
  'duplicate',
  'a repeated swipe is idempotently rejected'
);

SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000914'
  ),
  'passed profiles do not appear again'
);

SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000916', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000916","role":"authenticated"}',
  true
);
SELECT extensions.throws_ok(
  $$SELECT public.vyom_swipe_record_v1(
      '00000000-0000-0000-0000-000000000912', 'like'
    )$$,
  '42501',
  NULL,
  'under-18 users are rejected by the server-side Swipe RPC'
);
SELECT extensions.throws_ok(
  $$SELECT public.vyom_swipe_set_dating_enabled_v1(true)$$,
  '42501',
  NULL,
  'under-18 users cannot enable dating discovery'
);
SELECT extensions.throws_ok(
  $$SELECT * FROM public.vyom_swipe_candidates_v1()$$,
  '42501',
  NULL,
  'under-18 users cannot access dating recommendations'
);
SELECT extensions.throws_ok(
  $$SELECT * FROM public.vyom_swipe_matches_v1()$$,
  '42501',
  NULL,
  'under-18 users cannot access dating matches'
);

SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000911', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000911","role":"authenticated"}',
  true
);
SELECT extensions.throws_ok(
  $$INSERT INTO public.vyom_swipe_matches (user_low, user_high)
    VALUES (
      '00000000-0000-0000-0000-000000000911',
      '00000000-0000-0000-0000-000000000912'
    )$$,
  '42501',
  NULL,
  'clients cannot manufacture match records'
);

SELECT extensions.is(
  public.vyom_swipe_record_v1(
    '00000000-0000-0000-0000-000000000912', 'like'
  )->>'status',
  'like',
  'right swipe persists a like without manufacturing a match'
);

SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000912', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000912","role":"authenticated"}',
  true
);

SELECT extensions.is(
  public.vyom_swipe_record_v1(
    '00000000-0000-0000-0000-000000000911', 'like'
  )->>'status',
  'matched',
  'a mutual like creates an active match and chat handoff'
);

RESET ROLE;
SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.vyom_swipe_matches m
    WHERE m.user_low = '00000000-0000-0000-0000-000000000911'
      AND m.user_high = '00000000-0000-0000-0000-000000000912'
      AND m.status = 'active'
  ),
  1,
  'mutual likes create exactly one match row'
);

SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.vyom_swipe_match_notifications n
    JOIN public.vyom_swipe_matches m ON m.id = n.match_id
    WHERE m.user_low = '00000000-0000-0000-0000-000000000911'
      AND m.user_high = '00000000-0000-0000-0000-000000000912'
  ),
  2,
  'a mutual match creates one idempotent notification event per participant'
);

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000912', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000912","role":"authenticated"}',
  true
);

SELECT extensions.is(
  (public.vyom_swipe_record_v1(
    '00000000-0000-0000-0000-000000000911', 'like'
  )->>'new_match')::boolean,
  false,
  'replayed mutual likes do not create or notify a duplicate match'
);
RESET ROLE;
SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.vyom_swipe_match_notifications n
    JOIN public.vyom_swipe_matches m ON m.id = n.match_id
    WHERE m.user_low = '00000000-0000-0000-0000-000000000911'
      AND m.user_high = '00000000-0000-0000-0000-000000000912'
  ),
  2,
  'replayed mutual likes do not duplicate notification events'
);

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000912', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000912","role":"authenticated"}',
  true
);
SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000911'
      AND c.participant_b = '00000000-0000-0000-0000-000000000912'
  ),
  1,
  'the existing chat is readable while the Swipe match is active'
);

SELECT extensions.ok(
  public.vyom_swipe_unmatch_v1((
    SELECT m.id FROM public.vyom_swipe_matches m
    WHERE m.user_low = '00000000-0000-0000-0000-000000000911'
      AND m.user_high = '00000000-0000-0000-0000-000000000912'
  )),
  'either match participant can unmatch'
);

SELECT extensions.is(
  public.vyom_can_message_user_v1('00000000-0000-0000-0000-000000000911'),
  false,
  'unmatching immediately revokes further chat authorization'
);
SELECT extensions.is(
  (
    SELECT pg_catalog.count(*)::integer
    FROM public.conversations c
    WHERE c.participant_a = '00000000-0000-0000-0000-000000000911'
      AND c.participant_b = '00000000-0000-0000-0000-000000000912'
  ),
  0,
  'unmatched users cannot reopen the old conversation through existing RLS'
);

SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000911', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000911","role":"authenticated"}',
  true
);
SELECT public.vyom_swipe_record_v1(
  '00000000-0000-0000-0000-000000000913', 'like'
);

SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000913', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000913","role":"authenticated"}',
  true
);
SELECT public.vyom_swipe_record_v1(
  '00000000-0000-0000-0000-000000000911', 'like'
);
SELECT extensions.ok(
  public.set_explore_user_control(
    '00000000-0000-0000-0000-000000000911', 'block', true
  ),
  'blocking a Swipe match uses the existing block control'
);

RESET ROLE;
SELECT extensions.is(
  (
    SELECT m.status
    FROM public.vyom_swipe_matches m
    WHERE m.user_low = '00000000-0000-0000-0000-000000000911'
      AND m.user_high = '00000000-0000-0000-0000-000000000913'
  ),
  'blocked',
  'blocking synchronizes and permanently ends the Swipe match'
);

SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000911', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000911","role":"authenticated"}',
  true
);
INSERT INTO public.user_reports (
  reporter_id, reported_user_id, category, details, status
)
VALUES (
  '00000000-0000-0000-0000-000000000911',
  '00000000-0000-0000-0000-000000000915',
  'Safety test', '', 'open'
);
SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1
    FROM public.vyom_swipe_candidates_v1(50, NULL, NULL) c
    WHERE c.profile_id = '00000000-0000-0000-0000-000000000915'
  ),
  'open safety reports exclude the reported account from discovery'
);

SELECT extensions.ok(
  (
    public.vyom_swipe_ensure_trial_v1()->>'trial_expires_at'
  )::timestamptz >
  (
    public.vyom_swipe_ensure_trial_v1()->>'trial_started_at'
  )::timestamptz,
  'the server initializes one persistent 30-day adult trial'
);
SELECT extensions.ok(
  (public.vyom_swipe_ensure_trial_v1()->>'trial_active')::boolean,
  'an eligible adult can use the trial before its expiry'
);

WITH first_access AS (
  SELECT public.vyom_swipe_ensure_trial_v1() AS access
), second_access AS (
  SELECT public.vyom_swipe_ensure_trial_v1() AS access
)
SELECT extensions.is(
  (SELECT access->>'trial_started_at' FROM first_access),
  (SELECT access->>'trial_started_at' FROM second_access),
  'repeated access checks never reset the adult trial'
);

RESET ROLE;
UPDATE public.user_entitlements
SET dating_trial_started_at = pg_catalog.now() - interval '31 days',
    dating_trial_expires_at = pg_catalog.now() - interval '1 day',
    tier = 'free',
    status = 'inactive',
    is_active = false,
    expires_at = NULL
WHERE user_id = '00000000-0000-0000-0000-000000000911';
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config(
  'request.jwt.claim.sub', '00000000-0000-0000-0000-000000000911', true
);
SELECT pg_catalog.set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000911","role":"authenticated"}',
  true
);
SELECT extensions.ok(
  NOT (public.vyom_swipe_ensure_trial_v1()->>'trial_active')::boolean,
  'an expired trial does not unlock trial-only access'
);
SELECT extensions.ok(
  (public.vyom_swipe_ensure_trial_v1()->>'basic_swipes_free')::boolean,
  'basic swipe and mutual matching remain free after trial expiry'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_grant_existing_adult_trials_v1(pg_catalog.now())$$,
  '42501',
  NULL,
  'authenticated users cannot invoke existing-user trial rollout'
);

RESET ROLE;
SET LOCAL ROLE service_role;
SELECT pg_catalog.set_config('request.jwt.claim.role', 'service_role', true);
SELECT pg_catalog.set_config('request.jwt.claims', '{"role":"service_role"}', true);
SELECT extensions.ok(
  public.vyom_grant_existing_adult_trials_v1(pg_catalog.now()) >= 0,
  'service_role can invoke gated existing-user trial rollout'
);
SELECT extensions.ok(
  NOT EXISTS (
    SELECT 1 FROM public.user_entitlements e
    WHERE e.user_id = '00000000-0000-0000-0000-000000000916'
      AND e.dating_trial_started_at IS NOT NULL
  ),
  'teen accounts never receive a dating trial from rollout'
);

SELECT * FROM extensions.finish();
ROLLBACK;

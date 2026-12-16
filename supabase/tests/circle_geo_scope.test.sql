BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT plan(4);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'authenticated',
   'authenticated', 'circle-geo-owner@example.invalid', '', pg_catalog.now(),
   '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000102', 'authenticated',
   'authenticated', 'circle-geo-member@example.invalid', '', pg_catalog.now(),
   '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000103', 'authenticated',
   'authenticated', 'circle-geo-applicant@example.invalid', '', pg_catalog.now(),
   '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.profiles (
  id, first_name, age, is_private, is_suspended, is_incognito
)
VALUES
  ('00000000-0000-0000-0000-000000000101', 'CircleOwner', 30, false, false, false),
  ('00000000-0000-0000-0000-000000000102', 'CircleMember', 29, false, false, false),
  ('00000000-0000-0000-0000-000000000103', 'CircleApplicant', 28, false, false, false)
ON CONFLICT (id) DO UPDATE SET
  is_suspended = false,
  is_incognito = false;

INSERT INTO public.communities (
  id, name, category, description, requires_approval, created_by,
  geo_scope, radius_km, country, latitude, longitude
)
VALUES
  ('00000000-0000-0000-0000-000000000201', 'Nearby scope test',
   'Social', 'Location scope is discovery-only', false,
   '00000000-0000-0000-0000-000000000101',
   'nearby', 5, '', 43.6532, -79.3832),
  ('00000000-0000-0000-0000-000000000202', 'Country approval test',
   'Social', 'Approval remains enforced', true,
   '00000000-0000-0000-0000-000000000101',
   'country', 50, 'Canada', NULL, NULL)
ON CONFLICT (id) DO UPDATE SET
  requires_approval = EXCLUDED.requires_approval,
  geo_scope = EXCLUDED.geo_scope,
  radius_km = EXCLUDED.radius_km,
  country = EXCLUDED.country,
  latitude = EXCLUDED.latitude,
  longitude = EXCLUDED.longitude;

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000102',
  true
);

SELECT lives_ok(
  $$SELECT public.apply_to_community_v1(
    '00000000-0000-0000-0000-000000000201',
    '',
    0,
    0,
    'Atlantis'
  )$$,
  'forged location values are ignored for open-circle membership'
);

SELECT is(
  (
    SELECT status
    FROM public.community_members
    WHERE community_id = '00000000-0000-0000-0000-000000000201'
      AND user_id = '00000000-0000-0000-0000-000000000102'
  ),
  'active',
  'an open nearby circle can be joined without treating GPS as authorization'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000103',
  true
);

SELECT lives_ok(
  $$SELECT public.apply_to_community_v1(
    '00000000-0000-0000-0000-000000000202',
    '',
    0,
    0,
    'Atlantis'
  )$$,
  'location scope does not bypass required administrator approval'
);

SELECT is(
  (
    SELECT count(*)::integer
    FROM public.community_join_requests
    WHERE community_id = '00000000-0000-0000-0000-000000000202'
      AND user_id = '00000000-0000-0000-0000-000000000103'
      AND status = 'pending'
  ),
  1,
  'country-scoped application still waits for administrator approval'
);

RESET ROLE;
SELECT * FROM finish();
ROLLBACK;

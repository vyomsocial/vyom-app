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
  ('00000000-0000-0000-0000-000000000101', 'authenticated',
    'authenticated', 'r2-owner@example.invalid', '', pg_catalog.now(),
    '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now()),
  ('00000000-0000-0000-0000-000000000104', 'authenticated',
    'authenticated', 'r2-outsider@example.invalid', '', pg_catalog.now(),
    '{}'::jsonb, '{}'::jsonb, pg_catalog.now(), pg_catalog.now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.media_assets (
  id,
  owner_id,
  purpose,
  object_key,
  content_type,
  byte_size,
  idempotency_key,
  status
)
VALUES (
  '00000000-0000-0000-0000-000000000201',
  '00000000-0000-0000-0000-000000000101',
  'verification',
  'users/00000000-0000-0000-0000-000000000101/verification/asset.jpg',
  'image/jpeg',
  1024,
  '00000000-0000-0000-0000-000000000202',
  'ready'
)
ON CONFLICT (id) DO UPDATE SET status = EXCLUDED.status;

SELECT extensions.plan(4);

SELECT extensions.ok(
  (SELECT relrowsecurity FROM pg_catalog.pg_class
   WHERE oid = 'public.media_assets'::regclass),
  'media asset metadata has row-level security enabled'
);

SELECT extensions.ok(
  NOT has_table_privilege('authenticated', 'public.media_assets', 'SELECT'),
  'authenticated clients cannot query private R2 object keys'
);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000101',
  true
);
SELECT extensions.ok(
  public.vyom_can_read_media_asset_v1(
    '00000000-0000-0000-0000-000000000201'
  ),
  'asset owner can resolve a ready R2 asset'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000104',
  true
);
SELECT extensions.is(
  public.vyom_can_read_media_asset_v1(
    '00000000-0000-0000-0000-000000000201'
  ),
  false,
  'another user cannot resolve a private verification asset'
);

RESET ROLE;
SELECT * FROM extensions.finish();
ROLLBACK;

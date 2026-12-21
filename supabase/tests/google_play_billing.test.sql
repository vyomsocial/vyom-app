BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(17);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES
  ('00000000-0000-0000-0000-000000000991', 'authenticated',
   'authenticated', 'billing-adult@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now()),
  ('00000000-0000-0000-0000-000000000992', 'authenticated',
   'authenticated', 'billing-teen@example.invalid', '', now(),
   '{}'::jsonb, '{}'::jsonb, now(), now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.user_profiles (user_id, date_of_birth_private, age_verification_status)
VALUES
  (
    '00000000-0000-0000-0000-000000000991',
    ((CURRENT_DATE - INTERVAL '30 years')::date::timestamp AT TIME ZONE 'UTC'),
    'age_verified'
  ),
  (
    '00000000-0000-0000-0000-000000000992',
    ((CURRENT_DATE - INTERVAL '16 years')::date::timestamp AT TIME ZONE 'UTC'),
    'age_restricted'
  )
ON CONFLICT (user_id) DO NOTHING;

INSERT INTO public.profiles (id, age, is_private, is_verified)
VALUES
  ('00000000-0000-0000-0000-000000000991', 30, false, false),
  ('00000000-0000-0000-0000-000000000992', 16, true, false)
ON CONFLICT (id) DO NOTHING;

SELECT extensions.ok(
  private.vyom_user_is_adult_v1('00000000-0000-0000-0000-000000000991'),
  'adult test account is eligible for billing'
);

SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000991',
  true
);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000991","role":"service_role"}',
  true
);
SET LOCAL ROLE service_role;

SELECT extensions.is(
  (public.vyom_record_play_purchase_v1(
    '00000000-0000-0000-0000-000000000991',
    'vyom_premium',
    repeat('a', 64),
    'active',
    'GPA.premium-order',
    now() + interval '30 days',
    true,
    1
  ) ->> 'granted')::boolean,
  true,
  'verified premium purchase activates its subscription entitlement'
);

SELECT extensions.is(
  (SELECT is_active
   FROM public.user_entitlements
   WHERE user_id = '00000000-0000-0000-0000-000000000991'),
  true,
  'verified premium is available to existing premium-feature checks'
);

SELECT extensions.is(
  (public.vyom_record_play_purchase_v1(
    '00000000-0000-0000-0000-000000000991',
    'vyom_premium',
    repeat('a', 64),
    'active',
    'GPA.premium-order',
    now() + interval '30 days',
    true,
    1
  ) ->> 'duplicate')::boolean,
  true,
  'replaying the same subscription token is idempotent'
);

SELECT extensions.is(
  (SELECT count(*)::integer FROM public.play_purchase_records
   WHERE purchase_token_hash = repeat('a', 64)),
  1,
  'a purchase token can only create one ledger row'
);

SELECT extensions.is(
  (public.vyom_record_play_purchase_v1(
    '00000000-0000-0000-0000-000000000991',
    'vyom_profile_boost',
    repeat('b', 64),
    'active',
    'GPA.boost-order',
    NULL,
    false,
    2
  ) ->> 'granted')::boolean,
  true,
  'a verified one-time purchase grants its Play-confirmed quantity'
);

SELECT extensions.is(
  (public.vyom_record_play_purchase_v1(
    '00000000-0000-0000-0000-000000000991',
    'vyom_profile_boost',
    repeat('b', 64),
    'active',
    'GPA.boost-order',
    NULL,
    false,
    2
  ) ->> 'duplicate')::boolean,
  true,
  'replaying a consumed one-time purchase does not grant credits twice'
);

SELECT extensions.is(
  (SELECT profile_boost_credits
   FROM public.user_entitlements
   WHERE user_id = '00000000-0000-0000-0000-000000000991'),
  2,
  'duplicate verification leaves the one-time credit balance unchanged'
);

RESET ROLE;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000991',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000991","role":"authenticated"}',
  true
);
SET LOCAL ROLE authenticated;

SELECT extensions.lives_ok(
  $$SELECT public.vyom_consume_billing_credit_v1('vyom_profile_boost')$$,
  'an eligible adult can consume one verified boost credit'
);

SELECT extensions.is(
  (SELECT profile_boost_credits
   FROM public.user_entitlements
   WHERE user_id = '00000000-0000-0000-0000-000000000991'),
  1,
  'credit consumption decrements the visible balance atomically'
);

RESET ROLE;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000991',
  true
);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000991","role":"service_role"}',
  true
);
SET LOCAL ROLE service_role;

SELECT extensions.is(
  (public.vyom_record_play_purchase_v1(
    '00000000-0000-0000-0000-000000000991',
    'vyom_profile_boost',
    repeat('b', 64),
    'refunded',
    'GPA.boost-order',
    NULL,
    false,
    2
  ) ->> 'granted')::boolean,
  false,
  'refund processing does not grant the refunded purchase'
);

SELECT extensions.is(
  (SELECT profile_boost_credits
   FROM public.user_entitlements
   WHERE user_id = '00000000-0000-0000-0000-000000000991'),
  0,
  'refund removes only the unspent purchased credit'
);

SELECT public.vyom_record_play_purchase_v1(
  '00000000-0000-0000-0000-000000000991',
  'vyom_premium',
  repeat('a', 64),
  'cancelled',
  'GPA.premium-order',
  now() + interval '30 days',
  false,
  1
);

SELECT extensions.ok(
  COALESCE(((public.vyom_get_my_entitlement_v1()) ->> 'is_active')::boolean, false),
  'cancelled subscription remains available through its paid expiry'
);

SELECT public.vyom_record_play_purchase_v1(
  '00000000-0000-0000-0000-000000000991',
  'vyom_premium',
  repeat('a', 64),
  'expired',
  'GPA.premium-order',
  now() - interval '1 day',
  false,
  1
);

SELECT extensions.is(
  COALESCE(((public.vyom_get_my_entitlement_v1()) ->> 'is_active')::boolean, false),
  false,
  'expired subscription no longer unlocks premium'
);

SELECT extensions.is(
  (SELECT is_active
   FROM public.user_entitlements
   WHERE user_id = '00000000-0000-0000-0000-000000000991'),
  false,
  'expired subscription clears the stored premium-feature flag'
);

SELECT extensions.is(
  (SELECT is_verified
   FROM public.profiles
   WHERE id = '00000000-0000-0000-0000-000000000991'),
  false,
  'billing never changes identity verification'
);

SELECT extensions.throws_ok(
  $$SELECT public.vyom_record_play_purchase_v1(
      '00000000-0000-0000-0000-000000000992',
      'vyom_premium',
      repeat('c', 64),
      'active',
      'GPA.teen-order',
      now() + interval '30 days',
      true,
      1
    )$$,
  '42501',
  NULL,
  'teen accounts cannot receive dating subscription entitlements'
);

SELECT * FROM extensions.finish();
ROLLBACK;

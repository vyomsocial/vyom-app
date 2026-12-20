BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;
SELECT extensions.plan(26);

SELECT extensions.ok(
  NOT has_function_privilege(
    'authenticated',
    'public.vyom_guardian_consent_prepare_v1(uuid,text,text)',
    'EXECUTE'
  ),
  'authenticated users cannot prepare verification tokens'
);
SELECT extensions.ok(
  has_function_privilege(
    'service_role',
    'public.vyom_guardian_consent_prepare_v1(uuid,text,text)',
    'EXECUTE'
  ),
  'only the service role can prepare verification tokens'
);
SELECT extensions.ok(
  has_function_privilege(
    'authenticated',
    'public.vyom_guardian_consent_request_status_v1()',
    'EXECUTE'
  ),
  'authenticated users can read their own consent status through the RPC'
);
SELECT extensions.ok(
  NOT has_table_privilege(
    'authenticated',
    'public.guardian_consent_challenges',
    'SELECT'
  ),
  'authenticated users cannot read challenge tokens'
);
SELECT extensions.ok(
  (SELECT relrowsecurity
   FROM pg_class
   WHERE oid = 'public.guardian_consent_challenges'::regclass),
  'guardian challenge table has row-level security enabled'
);

INSERT INTO auth.users (
  id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
VALUES (
  '00000000-0000-0000-0000-000000000981',
  'authenticated',
  'authenticated',
  'guardian-test-teen@example.invalid',
  '',
  now(),
  '{}'::jsonb,
  '{}'::jsonb,
  now(),
  now()
)
ON CONFLICT (id) DO NOTHING;

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000981',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000981","role":"authenticated"}',
  true
);
SELECT extensions.is(
  (public.verify_my_dob_v2(
    (CURRENT_DATE - interval '16 years')::date,
    'guardian@example.invalid'
  ) ->> 'parental_consent_status'),
  'pending_verification',
  'teen DOB verification creates a restricted pending profile'
);

RESET ROLE;
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SET LOCAL ROLE service_role;

SELECT extensions.is(
  (public.vyom_guardian_consent_prepare_v1(
    '00000000-0000-0000-0000-000000000981',
    repeat('a', 64),
    repeat('b', 64)
  ) ->> 'ok')::boolean,
  true,
  'resend preparation creates a pending challenge atomically'
);
UPDATE public.guardian_consent_challenges
SET created_at = now() - interval '61 seconds'
WHERE token_hash = repeat('a', 64);
SELECT extensions.is(
  (public.vyom_guardian_consent_prepare_v1(
    '00000000-0000-0000-0000-000000000981',
    repeat('c', 64),
    repeat('d', 64)
  ) ->> 'ok')::boolean,
  true,
  'a later resend safely handles a prior pending challenge'
);
SELECT extensions.is(
  (SELECT status
   FROM public.guardian_consent_challenges
   WHERE token_hash = repeat('a', 64)),
  'expired',
  'resend invalidates all previous pending tokens'
);
SELECT extensions.is(
  (SELECT count(*)::integer
   FROM public.guardian_consent_challenges
   WHERE user_id = '00000000-0000-0000-0000-000000000981'
     AND status = 'pending'),
  1,
  'only the latest request remains pending after resend'
);
SELECT extensions.is(
  (public.vyom_guardian_consent_decide_v1(
    repeat('a', 64),
    'approve',
    repeat('b', 64)
  ) ->> 'reason'),
  'already_used',
  'superseded tokens cannot be redeemed'
);

RESET ROLE;
CREATE OR REPLACE FUNCTION public.guardian_consent_test_fail_verified()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF NEW.parental_consent_status = 'verified' THEN
    RAISE EXCEPTION 'forced guardian profile failure';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER guardian_consent_test_fail_verified
BEFORE UPDATE OF parental_consent_status ON public.user_profiles
FOR EACH ROW
EXECUTE FUNCTION public.guardian_consent_test_fail_verified();
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SET LOCAL ROLE service_role;
SELECT extensions.throws_ok(
  $$SELECT public.vyom_guardian_consent_decide_v1(
    repeat('c', 64),
    'approve',
    repeat('d', 64)
  )$$,
  'P0001',
  'forced guardian profile failure',
  'approval surfaces profile-write failure'
);
SELECT extensions.is(
  (SELECT status
   FROM public.guardian_consent_challenges
   WHERE token_hash = repeat('c', 64)),
  'pending',
  'challenge update rolls back when profile update fails'
);

RESET ROLE;
DROP TRIGGER guardian_consent_test_fail_verified ON public.user_profiles;
DROP FUNCTION public.guardian_consent_test_fail_verified();
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SET LOCAL ROLE service_role;

SELECT extensions.is(
  (public.vyom_guardian_consent_decide_v1(
    repeat('c', 64),
    'approve',
    repeat('d', 64)
  ) ->> 'ok')::boolean,
  true,
  'guardian approval atomically verifies challenge and profile'
);
SELECT extensions.is(
  (SELECT parental_consent_status
   FROM public.user_profiles
   WHERE user_id = '00000000-0000-0000-0000-000000000981'),
  'verified',
  'approval activates verified consent only after the decision'
);
SELECT extensions.is(
  (public.vyom_guardian_consent_decide_v1(
    repeat('c', 64),
    'approve',
    repeat('d', 64)
  ) ->> 'ok')::boolean,
  false,
  'a redeemed consent token cannot be replayed'
);
SELECT extensions.is(
  (public.vyom_guardian_consent_guardian_revoke_v1(repeat('d', 64)) ->> 'ok')::boolean,
  true,
  'guardian revocation succeeds only with its separate token'
);
SELECT extensions.is(
  (SELECT parental_consent_status
   FROM public.user_profiles
   WHERE user_id = '00000000-0000-0000-0000-000000000981'),
  'revoked',
  'guardian revocation immediately removes verified eligibility'
);

UPDATE public.guardian_consent_challenges
SET created_at = now() - interval '61 seconds'
WHERE user_id = '00000000-0000-0000-0000-000000000981';
SELECT extensions.is(
  (public.vyom_guardian_consent_prepare_v1(
    '00000000-0000-0000-0000-000000000981',
    repeat('e', 64),
    repeat('f', 64)
  ) ->> 'ok')::boolean,
  true,
  'a revoked account can prepare a new consent request'
);
SELECT extensions.is(
  (public.vyom_guardian_consent_decide_v1(
    repeat('e', 64),
    'decline',
    NULL
  ) ->> 'ok')::boolean,
  true,
  'guardian decline atomically updates the challenge and profile'
);
SELECT extensions.is(
  (SELECT parental_consent_status
   FROM public.user_profiles
   WHERE user_id = '00000000-0000-0000-0000-000000000981'),
  'declined',
  'declined consent leaves the teen account restricted'
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000981',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000981","role":"authenticated"}',
  true
);
SELECT extensions.is(
  (public.vyom_guardian_consent_update_email_v1('new-guardian@example.invalid') ->> 'ok')::boolean,
  true,
  'an authenticated teen can update only the registered guardian email'
);
SELECT extensions.is(
  (SELECT parental_consent_status
   FROM public.user_profiles
   WHERE user_id = '00000000-0000-0000-0000-000000000981'),
  'pending_verification',
  'changing guardian email returns the profile to restricted pending status'
);
SELECT extensions.is(
  (SELECT count(*)::integer
   FROM public.guardian_consent_audit
   WHERE user_id = '00000000-0000-0000-0000-000000000981'
     AND event_type IN (
       'guardian_consent_approved',
       'guardian_consent_declined',
       'guardian_consent_revoked_by_guardian'
     )),
  3,
  'approval, decline, and revocation are audited without raw tokens'
);

RESET ROLE;
SELECT set_config('request.jwt.claim.sub', '', true);
SELECT set_config('request.jwt.claim.role', 'service_role', true);
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SET LOCAL ROLE service_role;
UPDATE public.guardian_consent_challenges
SET created_at = now() - interval '61 seconds'
WHERE user_id = '00000000-0000-0000-0000-000000000981';
SELECT public.vyom_guardian_consent_prepare_v1(
  '00000000-0000-0000-0000-000000000981',
  repeat('1', 64),
  repeat('2', 64)
);

RESET ROLE;
SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claim.sub',
  '00000000-0000-0000-0000-000000000981',
  true
);
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"00000000-0000-0000-0000-000000000981","role":"authenticated"}',
  true
);
SELECT public.vyom_guardian_consent_update_email_v1('another-guardian@example.invalid');
SELECT extensions.is(
  (SELECT status
   FROM public.guardian_consent_challenges
   WHERE token_hash = repeat('1', 64)),
  'expired',
  'changing guardian email invalidates every pending challenge'
);
SELECT extensions.is(
  (SELECT parental_consent_status
   FROM public.user_profiles
   WHERE user_id = '00000000-0000-0000-0000-000000000981'),
  'pending_verification',
  'email changes keep the profile restricted pending fresh consent'
);

SELECT * FROM extensions.finish();
ROLLBACK;

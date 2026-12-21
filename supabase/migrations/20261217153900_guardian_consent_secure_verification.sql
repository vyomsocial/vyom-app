BEGIN;

CREATE TABLE IF NOT EXISTS public.guardian_consent_challenges (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  guardian_email text NOT NULL,
  token_hash text NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'verified', 'declined', 'expired')),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  verified_at timestamptz,
  used_at timestamptz,
  attempt_count integer NOT NULL DEFAULT 0,
  UNIQUE (token_hash)
);

CREATE INDEX IF NOT EXISTS guardian_consent_challenges_user_created_idx
  ON public.guardian_consent_challenges(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS public.guardian_consent_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  challenge_id uuid REFERENCES public.guardian_consent_challenges(id) ON DELETE SET NULL,
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL,
  actor text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb
);

ALTER TABLE public.guardian_consent_challenges ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guardian_consent_audit ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.guardian_consent_challenges
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.guardian_consent_audit
  FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.guardian_consent_challenges
  TO service_role;
GRANT ALL ON TABLE public.guardian_consent_audit
  TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_guardian_consent_request_status_v1()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_row public.user_profiles;
  v_challenge public.guardian_consent_challenges;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '42501';
  END IF;
  SELECT * INTO v_row
  FROM public.user_profiles
  WHERE user_id = v_uid;
  IF NOT FOUND
     OR v_row.account_eligibility <> 'teen_safeguarded'
     OR v_row.age_tier <> 'teen_12_17'
     OR v_row.parental_consent_status IS NULL THEN
    RETURN jsonb_build_object(
      'status', 'unavailable',
      'can_request', false
    );
  END IF;

  SELECT * INTO v_challenge
  FROM public.guardian_consent_challenges
  WHERE user_id = v_uid
    AND status = 'pending'
  ORDER BY created_at DESC
  LIMIT 1;

  RETURN jsonb_build_object(
    'status', v_row.parental_consent_status,
    'guardian_email', v_row.parent_guardian_email,
    'can_request',
      v_row.parental_consent_status = 'pending_verification'
      AND (
        v_challenge.id IS NULL
        OR v_challenge.created_at <= pg_catalog.now() - interval '60 seconds'
      ),
    'verified_at', v_row.parental_consent_verified_at
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_guardian_consent_request_status_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_guardian_consent_request_status_v1()
  TO authenticated;

COMMIT;

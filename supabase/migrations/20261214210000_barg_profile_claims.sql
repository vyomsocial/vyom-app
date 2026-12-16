-- BARG Profile Claim & Identity Verification System
-- Allows real BARG-origin users to claim their legacy BARG profile after
-- identity verification, while ensuring BARG profiles can be followed by new users.

BEGIN;

-- 1. Track claimed status on public.profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS claimed_by_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS claimed_at timestamptz;

-- 2. Claims table for identity-verified BARG profile ownership requests
CREATE TABLE IF NOT EXISTS public.barg_profile_claims (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  claimant_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_profile_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  barg_id text,
  barg_username text NOT NULL CHECK (length(btrim(barg_username)) BETWEEN 1 AND 120),
  verification_method text NOT NULL CHECK (
    verification_method IN ('email_match', 'phone_match', 'instagram_handle', 'selfie_and_bio')
  ),
  verification_handle text NOT NULL CHECK (length(btrim(verification_handle)) BETWEEN 1 AND 200),
  proof_note text NOT NULL DEFAULT '' CHECK (length(proof_note) <= 1000),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_barg_profile_claims_claimant
  ON public.barg_profile_claims (claimant_user_id, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS idx_barg_profile_claims_pending_unique
  ON public.barg_profile_claims (claimant_user_id, lower(barg_username))
  WHERE status = 'pending';

ALTER TABLE public.barg_profile_claims ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS barg_profile_claims_owner_select ON public.barg_profile_claims;
CREATE POLICY barg_profile_claims_owner_select
  ON public.barg_profile_claims FOR SELECT TO authenticated
  USING (claimant_user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS barg_profile_claims_owner_insert ON public.barg_profile_claims;
CREATE POLICY barg_profile_claims_owner_insert
  ON public.barg_profile_claims FOR INSERT TO authenticated
  WITH CHECK (
    claimant_user_id = (SELECT auth.uid())
    AND status = 'pending'
  );

-- 3. Server-side RPC to submit a BARG profile claim
CREATE OR REPLACE FUNCTION public.submit_barg_profile_claim_v1(
  p_barg_username text,
  p_verification_method text,
  p_verification_handle text,
  p_proof_note text DEFAULT '',
  p_target_profile_id uuid DEFAULT NULL,
  p_barg_id text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_clean_username text := lower(regexp_replace(btrim(COALESCE(p_barg_username, '')), '^@+', ''));
  v_clean_handle text := btrim(COALESCE(p_verification_handle, ''));
  v_already_claimed_by uuid;
  v_claim_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to claim a profile'
      USING ERRCODE = '42501';
  END IF;

  IF v_clean_username = '' OR v_clean_handle = '' THEN
    RAISE EXCEPTION 'Username and verification details are required'
      USING ERRCODE = '22023';
  END IF;

  IF p_target_profile_id IS NOT NULL THEN
    SELECT p.claimed_by_user_id
    INTO v_already_claimed_by
    FROM public.profiles p
    WHERE p.id = p_target_profile_id;

    IF v_already_claimed_by IS NOT NULL AND v_already_claimed_by <> v_uid THEN
      RAISE EXCEPTION 'This profile has already been claimed by its verified owner'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  INSERT INTO public.barg_profile_claims (
    claimant_user_id,
    target_profile_id,
    barg_id,
    barg_username,
    verification_method,
    verification_handle,
    proof_note,
    status
  )
  VALUES (
    v_uid,
    p_target_profile_id,
    NULLIF(btrim(COALESCE(p_barg_id, '')), ''),
    v_clean_username,
    p_verification_method,
    v_clean_handle,
    btrim(COALESCE(p_proof_note, '')),
    'pending'
  )
  ON CONFLICT (claimant_user_id, lower(barg_username)) WHERE status = 'pending'
  DO UPDATE SET
    verification_method = EXCLUDED.verification_method,
    verification_handle = EXCLUDED.verification_handle,
    proof_note = EXCLUDED.proof_note,
    updated_at = now()
  RETURNING id INTO v_claim_id;

  RETURN jsonb_build_object(
    'id', v_claim_id,
    'barg_username', v_clean_username,
    'status', 'pending'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.submit_barg_profile_claim_v1(text, text, text, text, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_barg_profile_claim_v1(text, text, text, text, uuid, text) TO authenticated;

COMMIT;

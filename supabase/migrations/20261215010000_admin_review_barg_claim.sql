-- Admin review workflow for BARG Profile Claims

ALTER TABLE public.barg_profile_claims
  ADD COLUMN IF NOT EXISTS admin_note text DEFAULT '',
  ADD COLUMN IF NOT EXISTS reviewed_at timestamptz;

CREATE OR REPLACE FUNCTION public.admin_review_barg_claim_v1(
  p_claim_id uuid,
  p_decision text,
  p_admin_note text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_claim public.barg_profile_claims%ROWTYPE;
  v_target public.profiles%ROWTYPE;
BEGIN
  IF NOT public.vyom_is_admin_v1() THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  IF p_decision NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected' USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_claim
  FROM public.barg_profile_claims
  WHERE id = p_claim_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Claim not found' USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.barg_profile_claims
  SET
    status = p_decision,
    admin_note = COALESCE(p_admin_note, ''),
    reviewed_at = now(),
    updated_at = now()
  WHERE id = p_claim_id;

  IF p_decision = 'approved' THEN
    -- Locate target BARG profile by target_profile_id or barg_username
    SELECT * INTO v_target
    FROM public.profiles
    WHERE (v_claim.target_profile_id IS NOT NULL AND id = v_claim.target_profile_id)
       OR lower(barg_username) = lower(v_claim.barg_username)
    ORDER BY (id = v_claim.target_profile_id) DESC NULLS LAST
    LIMIT 1;

    IF FOUND THEN
      UPDATE public.profiles
      SET
        claimed_by_user_id = v_claim.claimant_user_id,
        claimed_at = now(),
        barg_claim_status = 'approved',
        barg_ownership_verified_at = now(),
        updated_at = now()
      WHERE id = v_target.id;

      -- Grant claimant's VYOM profile access to legacy BARG identity & stats
      UPDATE public.profiles
      SET
        barg_user_id = COALESCE(NULLIF(barg_user_id, ''), v_target.barg_user_id),
        barg_username = COALESCE(NULLIF(barg_username, ''), v_target.barg_username),
        barg_followers_count = GREATEST(COALESCE(barg_followers_count, 0), COALESCE(v_target.barg_followers_count, 0)),
        barg_follows_count = GREATEST(COALESCE(barg_follows_count, 0), COALESCE(v_target.barg_follows_count, 0)),
        barg_claim_status = 'approved',
        barg_ownership_verified_at = now(),
        updated_at = now()
      WHERE id = v_claim.claimant_user_id;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'claim_id', p_claim_id,
    'status', p_decision
  );
END;
$$;

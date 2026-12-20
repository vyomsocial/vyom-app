ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_parental_consent_status_check;

ALTER TABLE public.user_profiles
  ADD CONSTRAINT user_profiles_parental_consent_status_check
  CHECK (
    parental_consent_status = ANY (
      ARRAY[
        'not_required'::text,
        'pending_verification'::text,
        'verified'::text,
        'declined'::text,
        'revoked'::text
      ]
    )
  );

CREATE OR REPLACE FUNCTION public.verify_my_adult_dob_v1(p_dob date)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_age integer;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;

  IF p_dob IS NULL OR p_dob > CURRENT_DATE THEN
    RAISE EXCEPTION 'A valid past date of birth is required'
      USING ERRCODE = '22023';
  END IF;

  v_age := EXTRACT(year FROM pg_catalog.age(CURRENT_DATE, p_dob))::integer;

  IF v_age BETWEEN 12 AND 17 THEN
    RAISE EXCEPTION
      'This account is eligible for Teen Mode, but a parent or guardian email is required. Update the app to call verify_my_dob_v2(p_dob, p_parent_email) and complete verified guardian consent.'
      USING ERRCODE = '22023';
  END IF;

  -- Keep legacy adult clients working, while routing all DOB decisions
  -- through the current server-side age eligibility implementation.
  RETURN public.verify_my_dob_v2(p_dob, NULL);
END;
$function$;

COMMENT ON FUNCTION public.verify_my_adult_dob_v1(date) IS
  'Legacy compatibility wrapper. Adult DOB verification delegates to verify_my_dob_v2. Ages 12-17 are not marked age-restricted by this legacy RPC; clients must collect a guardian email and call verify_my_dob_v2(date,text).';

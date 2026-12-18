CREATE OR REPLACE FUNCTION public.verify_my_dob_v2(p_dob date, p_parent_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_age integer;
  v_existing_dob timestamptz;
  v_existing_status text;
  v_dob_ts timestamptz;
  v_clean_parent_email text;
  v_display_name text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;

  IF p_dob IS NULL OR p_dob > CURRENT_DATE THEN
    RAISE EXCEPTION 'A valid past date of birth is required' USING ERRCODE = '22023';
  END IF;

  v_age := EXTRACT(year FROM pg_catalog.age(CURRENT_DATE, p_dob))::integer;
  IF v_age < 0 OR v_age > 120 THEN
    RAISE EXCEPTION 'Date of birth is out of valid range' USING ERRCODE = '22023';
  END IF;

  SELECT COALESCE(
    (SELECT NULLIF(pg_catalog.btrim(p.full_name), '') FROM public.profiles p WHERE p.id = v_uid),
    (SELECT NULLIF(pg_catalog.btrim(p.first_name), '') FROM public.profiles p WHERE p.id = v_uid),
    'VYOM Member'
  ) INTO v_display_name;

  SELECT up.date_of_birth_private, up.age_verification_status
  INTO v_existing_dob, v_existing_status
  FROM public.user_profiles up
  WHERE up.user_id = v_uid;

  IF v_existing_status = 'age_restricted' THEN
    RAISE EXCEPTION 'Account is age-restricted' USING ERRCODE = '42501';
  END IF;

  IF v_existing_dob IS NOT NULL THEN
    IF (v_existing_dob::timestamptz AT TIME ZONE 'UTC')::date IS DISTINCT FROM p_dob THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process' USING ERRCODE = '42501';
    END IF;
    RETURN jsonb_build_object(
      'eligible', v_age >= 12,
      'age', v_age,
      'age_tier', CASE WHEN v_age >= 18 THEN 'adult_18_plus' ELSE 'teen_12_17' END,
      'teen_mode', v_age BETWEEN 12 AND 17,
      'age_verification_status', COALESCE(v_existing_status, 'age_verified')
    );
  END IF;

  IF v_age < 12 THEN
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id, display_name, age_verification_status, age_tier, teen_mode_enabled,
      account_eligibility, safety_review_status, restriction_reason
    )
    VALUES (
      v_uid, v_display_name, 'age_restricted', 'under_12_restricted', false,
      'restricted_minor', 'pending_review', 'Under-12 date of birth submitted during verification'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      age_verification_status = 'age_restricted',
      age_tier = 'under_12_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'pending_review',
      restriction_reason = 'Under-12 date of birth submitted during verification';

    UPDATE public.profiles SET is_suspended = true, is_incognito = true WHERE id = v_uid;
    RAISE EXCEPTION 'Users must be at least 12 years old to create a VYOM profile.' USING ERRCODE = '42501';
  END IF;

  v_dob_ts := (p_dob::timestamp AT TIME ZONE 'UTC');
  v_clean_parent_email := NULLIF(pg_catalog.lower(pg_catalog.btrim(COALESCE(p_parent_email, ''))), '');

  IF v_age BETWEEN 12 AND 17 THEN
    -- Correct single-backslash PostgreSQL regex escapes: the prior double-backslash
    -- pattern rejected valid addresses under standard_conforming_strings=on.
    IF v_clean_parent_email IS NULL OR v_clean_parent_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
      RAISE EXCEPTION 'A valid parent or guardian email is required for users aged 12-17.' USING ERRCODE = '22023';
    END IF;

    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id, display_name, date_of_birth_private, age_verification_status,
      age_verified_at, age_tier, teen_mode_enabled, account_eligibility,
      parent_guardian_email, parental_consent_status, parental_consent_requested_at,
      safety_review_status
    )
    VALUES (
      v_uid, v_display_name, v_dob_ts, 'age_verified',
      pg_catalog.now(), 'teen_12_17', true, 'teen_safeguarded',
      v_clean_parent_email, 'pending_verification', pg_catalog.now(), 'none'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      date_of_birth_private = EXCLUDED.date_of_birth_private,
      age_verification_status = 'age_verified',
      age_verified_at = COALESCE(public.user_profiles.age_verified_at, pg_catalog.now()),
      age_tier = 'teen_12_17',
      teen_mode_enabled = true,
      account_eligibility = 'teen_safeguarded',
      parent_guardian_email = EXCLUDED.parent_guardian_email,
      parental_consent_status = 'pending_verification',
      parental_consent_requested_at = COALESCE(public.user_profiles.parental_consent_requested_at, pg_catalog.now());

    RETURN jsonb_build_object(
      'eligible', true, 'age', v_age, 'age_tier', 'teen_12_17',
      'teen_mode', true, 'parental_consent_status', 'pending_verification',
      'age_verification_status', 'age_verified'
    );
  END IF;

  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
  INSERT INTO public.user_profiles (
    user_id, display_name, date_of_birth_private, age_verification_status,
    age_verified_at, age_tier, teen_mode_enabled, account_eligibility,
    parental_consent_status, safety_review_status
  )
  VALUES (
    v_uid, v_display_name, v_dob_ts, 'age_verified',
    pg_catalog.now(), 'adult_18_plus', false, 'eligible_adult',
    'not_required', 'none'
  )
  ON CONFLICT (user_id) DO UPDATE SET
    date_of_birth_private = EXCLUDED.date_of_birth_private,
    age_verification_status = 'age_verified',
    age_verified_at = COALESCE(public.user_profiles.age_verified_at, pg_catalog.now()),
    age_tier = 'adult_18_plus',
    teen_mode_enabled = false,
    account_eligibility = 'eligible_adult',
    parental_consent_status = 'not_required';

  RETURN jsonb_build_object(
    'eligible', true, 'age', v_age, 'age_tier', 'adult_18_plus',
    'teen_mode', false, 'parental_consent_status', 'not_required',
    'age_verification_status', 'age_verified'
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.verify_my_dob_v2(date,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.verify_my_dob_v2(date,text) TO authenticated, service_role;

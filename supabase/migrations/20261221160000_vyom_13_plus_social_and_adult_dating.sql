-- VYOM 13+ Social Platform & Adult-Only Dating Separation
-- Updates minimum registration age from 12 to 13, migrates eligible 13-17
-- legacy teen_12_17 records to teen_13_17, restricts any <13 records without
-- silent conversion, and records parental consent policy version & evidence.
-- NOTE: Local migration source only; do NOT deploy without explicit approval.

BEGIN;

-- 1. Extend user_profiles age_tier constraint and consent evidence columns
ALTER TABLE public.user_profiles
  DROP CONSTRAINT IF EXISTS user_profiles_age_tier_check;

ALTER TABLE public.user_profiles
  ADD CONSTRAINT user_profiles_age_tier_check
  CHECK (
    age_tier IN (
      'unknown',
      'under_12_restricted',
      'under_13_restricted',
      'teen_12_17',
      'teen_13_17',
      'adult_18_plus'
    )
  );

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS parental_consent_policy_version text,
  ADD COLUMN IF NOT EXISTS parental_consent_evidence jsonb NOT NULL DEFAULT '{}'::jsonb;

-- 2. Safely handle legacy records without silently converting <13 accounts
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

-- Legacy 13-17 accounts labeled teen_12_17 -> teen_13_17
UPDATE public.user_profiles
SET age_tier = 'teen_13_17',
    teen_mode_enabled = true,
    account_eligibility = 'teen_safeguarded',
    parental_consent_policy_version = COALESCE(parental_consent_policy_version, '2026-12-21-v2'),
    updated_at = pg_catalog.now()
WHERE age_tier = 'teen_12_17'
  AND private.vyom_user_age_v1(user_id) BETWEEN 13 AND 17;

-- Any existing account under 13 (including legacy age 12) -> restricted_minor (fail closed)
UPDATE public.user_profiles
SET age_tier = 'under_13_restricted',
    teen_mode_enabled = false,
    account_eligibility = 'restricted_minor',
    age_verification_status = 'age_restricted',
    safety_review_status = 'pending_review',
    restriction_reason = 'Minimum registration age updated to 13+',
    updated_at = pg_catalog.now()
WHERE date_of_birth_private IS NOT NULL
  AND private.vyom_user_age_v1(user_id) < 13;

UPDATE public.profiles p
SET is_suspended = true,
    is_incognito = true
FROM public.user_profiles up
WHERE up.user_id = p.id
  AND up.age_tier = 'under_13_restricted';

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

-- 3. Update server-authoritative age eligibility helpers to 13+
CREATE OR REPLACE FUNCTION private.vyom_user_is_eligible_member_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 13 AND 120,
    false
  );
$$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_teen_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 13 AND 17,
    false
  );
$$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_teen_social_eligible_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $fn$
  SELECT COALESCE((
    SELECT
      private.vyom_user_age_v1(up.user_id) BETWEEN 13 AND 17
      AND up.age_tier = 'teen_13_17'
      AND up.teen_mode_enabled IS TRUE
      AND up.account_eligibility = 'teen_safeguarded'
      AND up.age_verification_status IN ('age_verified', 'active')
      AND up.parental_consent_status = 'verified'
      AND up.parental_consent_verified_at IS NOT NULL
      AND COALESCE(p.is_suspended, false) = false
    FROM public.user_profiles up
    JOIN public.profiles p ON p.id = up.user_id
    WHERE up.user_id = p_user_id
  ), false);
$fn$;

-- 4. Update DOB trigger guard for 13+ and consent evidence immutability
CREATE OR REPLACE FUNCTION private.vyom_guard_private_dob_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_dob_date date;
  v_age integer;
  v_is_privileged boolean := (
    pg_catalog.current_setting('vyom.age_review_bypass', true) = 'true'
    OR COALESCE(auth.role(), '') = 'service_role'
  );
BEGIN
  IF TG_OP = 'UPDATE' AND NOT v_is_privileged THEN
    IF OLD.date_of_birth_private IS NOT NULL
       AND NEW.date_of_birth_private IS DISTINCT FROM OLD.date_of_birth_private THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
        USING ERRCODE = '42501';
    END IF;

    IF NEW.age_tier IS DISTINCT FROM OLD.age_tier
       OR NEW.teen_mode_enabled IS DISTINCT FROM OLD.teen_mode_enabled
       OR NEW.account_eligibility IS DISTINCT FROM OLD.account_eligibility
       OR NEW.age_verification_status IS DISTINCT FROM OLD.age_verification_status
       OR NEW.parental_consent_status IS DISTINCT FROM OLD.parental_consent_status
       OR NEW.parental_consent_verified_at IS DISTINCT FROM OLD.parental_consent_verified_at
       OR NEW.parental_consent_policy_version IS DISTINCT FROM OLD.parental_consent_policy_version
       OR NEW.parental_consent_evidence IS DISTINCT FROM OLD.parental_consent_evidence THEN
      RAISE EXCEPTION 'Age tier, Teen Mode, and consent status are server-managed'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF NEW.date_of_birth_private IS NULL THEN
    IF NEW.display_name IS NOT NULL OR NEW.gender IS NOT NULL
       OR NEW.pronouns IS NOT NULL OR NEW.headline IS NOT NULL
       OR NEW.bio IS NOT NULL OR NEW.short_bio IS NOT NULL
       OR NEW.personal_intro IS NOT NULL OR NEW.about_me IS NOT NULL
       OR NEW.city IS NOT NULL OR NEW.country IS NOT NULL
       OR NEW.education IS NOT NULL OR NEW.profession IS NOT NULL THEN
      RAISE EXCEPTION 'Complete the age eligibility check before saving profile details'
        USING ERRCODE = '42501';
    END IF;

    NEW.age_tier := 'unknown';
    NEW.teen_mode_enabled := false;
    NEW.account_eligibility := 'pending_age_verification';
    IF NEW.age_verification_status IS NULL OR NEW.age_verification_status = 'age_verified' THEN
      NEW.age_verification_status := 'pending_age_verification';
    END IF;
    RETURN NEW;
  END IF;

  v_dob_date := (NEW.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date;
  IF v_dob_date > CURRENT_DATE THEN
    RAISE EXCEPTION 'Date of birth cannot be in the future'
      USING ERRCODE = '22023';
  END IF;

  v_age := EXTRACT(year FROM pg_catalog.age(CURRENT_DATE, v_dob_date))::integer;

  IF v_age < 13 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM requires users to be at least 13 years old'
      USING ERRCODE = '22023';
  END IF;

  IF to_jsonb(NEW) ? 'date_of_birth' THEN
    NEW.date_of_birth := v_dob_date;
  END IF;

  IF v_age BETWEEN 13 AND 17 THEN
    NEW.age_tier := 'teen_13_17';
    NEW.teen_mode_enabled := true;
    NEW.account_eligibility := 'teen_safeguarded';
  ELSE
    NEW.age_tier := 'adult_18_plus';
    NEW.teen_mode_enabled := false;
    NEW.account_eligibility := 'eligible_adult';
    NEW.parental_consent_status := 'not_required';
  END IF;

  IF NEW.parental_consent_status = 'verified' AND (TG_OP = 'INSERT' OR OLD.parental_consent_status IS DISTINCT FROM 'verified') THEN
    NEW.parental_consent_policy_version := COALESCE(NEW.parental_consent_policy_version, '2026-12-21-v2');
    IF NEW.parental_consent_evidence = '{}'::jsonb THEN
      NEW.parental_consent_evidence := jsonb_build_object(
        'method', 'email_token_verification',
        'verified_at', COALESCE(NEW.parental_consent_verified_at, pg_catalog.now()),
        'policy_version', NEW.parental_consent_policy_version
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$function$;

-- 5. Update verify_my_dob_v2 and verify_my_adult_dob_v1 for 13+
CREATE OR REPLACE FUNCTION public.verify_my_dob_v2(
  p_dob date,
  p_parent_email text DEFAULT NULL::text
)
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
      'eligible', v_age >= 13,
      'age', v_age,
      'age_tier', CASE WHEN v_age >= 18 THEN 'adult_18_plus' ELSE 'teen_13_17' END,
      'teen_mode', v_age BETWEEN 13 AND 17,
      'age_verification_status', COALESCE(v_existing_status, 'age_verified')
    );
  END IF;

  IF v_age < 13 THEN
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id, display_name, age_verification_status, age_tier, teen_mode_enabled,
      account_eligibility, safety_review_status, restriction_reason
    )
    VALUES (
      v_uid, v_display_name, 'age_restricted', 'under_13_restricted', false,
      'restricted_minor', 'pending_review', 'Under-13 date of birth submitted during verification'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      age_verification_status = 'age_restricted',
      age_tier = 'under_13_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'pending_review',
      restriction_reason = 'Under-13 date of birth submitted during verification';

    UPDATE public.profiles SET is_suspended = true, is_incognito = true WHERE id = v_uid;
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'false', true);
    RAISE EXCEPTION 'Users must be at least 13 years old to create a VYOM profile.' USING ERRCODE = '42501';
  END IF;

  v_dob_ts := (p_dob::timestamp AT TIME ZONE 'UTC');
  v_clean_parent_email := NULLIF(pg_catalog.lower(pg_catalog.btrim(COALESCE(p_parent_email, ''))), '');

  IF v_age BETWEEN 13 AND 17 THEN
    IF v_clean_parent_email IS NULL OR v_clean_parent_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
      RAISE EXCEPTION 'A valid parent or guardian email is required for users aged 13-17.' USING ERRCODE = '22023';
    END IF;

    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id, display_name, date_of_birth_private, age_verification_status,
      age_verified_at, age_tier, teen_mode_enabled, account_eligibility,
      parent_guardian_email, parental_consent_status, parental_consent_requested_at,
      parental_consent_policy_version, safety_review_status
    )
    VALUES (
      v_uid, v_display_name, v_dob_ts, 'age_verified',
      pg_catalog.now(), 'teen_13_17', true, 'teen_safeguarded',
      v_clean_parent_email, 'pending_verification', pg_catalog.now(),
      '2026-12-21-v2', 'none'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      display_name = EXCLUDED.display_name,
      date_of_birth_private = EXCLUDED.date_of_birth_private,
      age_verification_status = 'age_verified',
      age_verified_at = pg_catalog.now(),
      age_tier = 'teen_13_17',
      teen_mode_enabled = true,
      account_eligibility = 'teen_safeguarded',
      parent_guardian_email = EXCLUDED.parent_guardian_email,
      parental_consent_status = 'pending_verification',
      parental_consent_requested_at = pg_catalog.now(),
      parental_consent_policy_version = '2026-12-21-v2',
      safety_review_status = 'none';
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

    RETURN jsonb_build_object(
      'eligible', true,
      'age', v_age,
      'age_tier', 'teen_13_17',
      'teen_mode', true,
      'age_verification_status', 'age_verified',
      'parental_consent_status', 'pending_verification',
      'policy_version', '2026-12-21-v2'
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
    display_name = EXCLUDED.display_name,
    date_of_birth_private = EXCLUDED.date_of_birth_private,
    age_verification_status = 'age_verified',
    age_verified_at = pg_catalog.now(),
    age_tier = 'adult_18_plus',
    teen_mode_enabled = false,
    account_eligibility = 'eligible_adult',
    parental_consent_status = 'not_required',
    safety_review_status = 'none';
  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

  RETURN jsonb_build_object(
    'eligible', true,
    'age', v_age,
    'age_tier', 'adult_18_plus',
    'teen_mode', false,
    'age_verification_status', 'age_verified',
    'parental_consent_status', 'not_required'
  );
END;
$function$;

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
    RAISE EXCEPTION 'Authentication is required' USING ERRCODE = '42501';
  END IF;

  IF p_dob IS NULL OR p_dob > CURRENT_DATE THEN
    RAISE EXCEPTION 'A valid past date of birth is required' USING ERRCODE = '22023';
  END IF;

  v_age := EXTRACT(year FROM pg_catalog.age(CURRENT_DATE, p_dob))::integer;

  IF v_age BETWEEN 13 AND 17 THEN
    RAISE EXCEPTION
      'This account is eligible for Teen Mode (13-17), but a parent or guardian email is required. Call verify_my_dob_v2(p_dob, p_parent_email) and complete verified guardian consent.'
      USING ERRCODE = '22023';
  END IF;

  RETURN public.verify_my_dob_v2(p_dob, NULL);
END;
$function$;

COMMIT;

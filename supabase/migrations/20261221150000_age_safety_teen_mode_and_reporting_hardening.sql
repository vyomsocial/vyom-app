BEGIN;

-- 1. Move inconsistent unknown-age / pending_age_verification accounts into fail-closed pending_verification
--    without fabricating DOB or modifying profile content.
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

UPDATE public.user_profiles
SET account_eligibility = 'pending_age_verification',
    age_verification_status = 'pending_age_verification',
    teen_mode_enabled = false,
    updated_at = pg_catalog.now()
WHERE (age_tier = 'unknown' AND account_eligibility = 'eligible_adult')
   OR (age_verification_status = 'pending_age_verification' AND account_eligibility = 'eligible_adult');

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

-- 2. Harden adult eligibility helper so unknown-age or teen_mode_enabled=true never passes
CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT COALESCE((
    SELECT
      private.vyom_user_age_v1(up.user_id) BETWEEN 18 AND 120
      AND up.age_tier = 'adult_18_plus'
      AND up.teen_mode_enabled IS FALSE
      AND up.account_eligibility = 'eligible_adult'
      AND up.age_verification_status IN ('age_verified', 'active')
    FROM public.user_profiles up
    WHERE up.user_id = p_user_id
  ), false);
$function$;

-- 3. Harden private.vyom_guard_private_dob_v1() to reject future DOB, enforce canonical DOB sync,
--    fail closed on missing DOB, and prevent client tampering with age_tier / teen_mode_enabled / eligibility.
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
       OR NEW.parental_consent_verified_at IS DISTINCT FROM OLD.parental_consent_verified_at THEN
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

  IF v_age < 12 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM requires users to be at least 12 years old'
      USING ERRCODE = '22023';
  END IF;

  -- Keep canonical DOB columns synchronized
  IF to_jsonb(NEW) ? 'date_of_birth' THEN
    NEW.date_of_birth := v_dob_date;
  END IF;

  -- Enforce Teen Mode flags server-side; client cannot disable Teen Mode for 12-17
  IF v_age BETWEEN 12 AND 17 THEN
    NEW.age_tier := 'teen_12_17';
    NEW.teen_mode_enabled := true;
    NEW.account_eligibility := 'teen_safeguarded';
  ELSE
    NEW.age_tier := 'adult_18_plus';
    NEW.teen_mode_enabled := false;
    NEW.account_eligibility := 'eligible_adult';
    NEW.parental_consent_status := 'not_required';
  END IF;

  RETURN NEW;
END;
$function$;

-- 4. Fix report_explore_user() so verified teens can safely report same-bracket teen users
--    and adults can report eligible adult users, with rate-limiting and idempotency.
DROP FUNCTION IF EXISTS public.report_explore_user(uuid, text);

CREATE OR REPLACE FUNCTION public.report_explore_user(
  p_target_user_id uuid,
  p_details text DEFAULT ''::text,
  p_category text DEFAULT 'explore_account'::text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_reporter_id uuid := auth.uid();
  v_category text := COALESCE(NULLIF(pg_catalog.btrim(p_category), ''), 'explore_account');
  v_details text := pg_catalog.btrim(COALESCE(p_details, ''));
  v_existing_id uuid;
  v_recent_count integer;
  v_report_id uuid;
BEGIN
  IF v_reporter_id IS NULL
     OR NOT public.is_current_member_active()
     OR p_target_user_id IS NULL
     OR p_target_user_id = v_reporter_id
     OR pg_catalog.char_length(v_details) > 1000 THEN
    RAISE EXCEPTION 'This member cannot be reported right now.' USING ERRCODE = '42501';
  END IF;

  IF v_category NOT IN (
    'explore_account', 'harassment', 'child_safety', 'spam', 'impersonation', 'other'
  ) THEN
    RAISE EXCEPTION 'Invalid report category.' USING ERRCODE = '22023';
  END IF;

  -- Enforce strict same-bracket eligibility (adult->adult or verified teen->verified teen)
  IF NOT private.vyom_users_same_social_bracket_v1(v_reporter_id, p_target_user_id)
     OR NOT EXISTS (
       SELECT 1 FROM public.profiles p
       WHERE p.id = p_target_user_id
         AND COALESCE(p.is_suspended, false) = false
     ) THEN
    RAISE EXCEPTION 'This member cannot be reported right now.' USING ERRCODE = '42501';
  END IF;

  -- Idempotent return for an existing open report by the same reporter/target/category
  SELECT r.id
  INTO v_existing_id
  FROM public.user_reports r
  WHERE r.reporter_id = v_reporter_id
    AND r.reported_user_id = p_target_user_id
    AND r.category = v_category
    AND r.status = 'open'
  ORDER BY r.created_at DESC
  LIMIT 1;

  IF v_existing_id IS NOT NULL THEN
    RETURN v_existing_id;
  END IF;

  -- Rate-limit report submissions per hour
  SELECT pg_catalog.count(*)::integer
  INTO v_recent_count
  FROM public.user_reports r
  WHERE r.reporter_id = v_reporter_id
    AND r.created_at >= pg_catalog.now() - interval '1 hour';

  IF v_recent_count >= 10 THEN
    RAISE EXCEPTION 'Report rate limit exceeded. Please try again later.' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.user_reports (reporter_id, reported_user_id, category, details, status)
  VALUES (v_reporter_id, p_target_user_id, v_category, v_details, 'open')
  RETURNING id INTO v_report_id;

  RETURN v_report_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.report_explore_user(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.report_explore_user(uuid, text, text) TO authenticated, service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;

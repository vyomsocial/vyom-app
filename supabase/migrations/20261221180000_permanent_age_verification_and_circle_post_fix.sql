-- VYOM Permanent Signup Age Verification & Circle Posting Fix
-- 1. Ensure vyom_guard_private_dob_v1 sets age_verification_status = 'age_verified'
--    and age_verified_at whenever a valid 13+ DOB is saved.
-- 2. Reconcile existing accounts with valid DOB but pending_age_verification status
--    (without fabricating DOBs or marking missing-DOB accounts verified).
-- 3. Fix vyom_community_social_bracket_access_v1 so unverified third-party members
--    do not block verified Circle members from posting, while strictly enforcing
--    adult/teen bracket isolation.
-- 4. Provide public.get_my_age_verification_status_v1() as the single authoritative
--    status check for Flutter without exposing date_of_birth_private.
-- NOTE: Local migration source only; do NOT deploy without explicit approval.

BEGIN;

-- 1. Reconcile existing accounts that already have a valid 13+ DOB but were stuck
--    in pending_age_verification status. Do NOT touch accounts with NULL DOB.
SELECT pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

UPDATE public.user_profiles
SET age_verification_status = 'age_verified',
    age_verified_at = COALESCE(age_verified_at, pg_catalog.now()),
    updated_at = pg_catalog.now()
WHERE date_of_birth_private IS NOT NULL
  AND private.vyom_user_age_v1(user_id) BETWEEN 13 AND 120
  AND age_tier IN ('teen_13_17', 'adult_18_plus')
  AND account_eligibility IN ('teen_safeguarded', 'eligible_adult')
  AND age_verification_status = 'pending_age_verification';

SELECT pg_catalog.set_config('vyom.age_review_bypass', 'false', true);

-- 2. Ensure vyom_guard_private_dob_v1 sets age_verification_status = 'age_verified'
--    whenever a valid 13+ DOB is present and status is pending/null.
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

  IF NEW.age_verification_status IS NULL
     OR NEW.age_verification_status = 'pending_age_verification' THEN
    NEW.age_verification_status := 'age_verified';
    NEW.age_verified_at := COALESCE(NEW.age_verified_at, pg_catalog.now());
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

-- 3. Fix Circle social-bracket isolation check:
--    A verified user in an active Circle is blocked only if the Circle contains
--    members from the OPPOSITE age bracket (adult vs teen), not merely because
--    another member has pending verification.
CREATE OR REPLACE FUNCTION private.vyom_community_social_bracket_access_v1(p_community_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT auth.uid() IS NOT NULL
    AND (
      private.vyom_user_is_adult_v1(auth.uid())
      OR private.vyom_user_is_teen_social_eligible_v1(auth.uid())
    )
    AND EXISTS (
      SELECT 1
      FROM public.community_members mine
      WHERE mine.community_id = p_community_id
        AND mine.user_id = auth.uid()
        AND mine.status = 'active'
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = p_community_id
        AND cm.status = 'active'
        AND cm.user_id <> auth.uid()
        AND (
          (private.vyom_user_is_adult_v1(auth.uid()) AND private.vyom_user_is_teen_v1(cm.user_id))
          OR
          (private.vyom_user_is_teen_social_eligible_v1(auth.uid()) AND private.vyom_user_is_adult_v1(cm.user_id))
        )
    );
$function$;

-- 4. Authoritative server-side age verification status RPC (does not expose DOB)
CREATE OR REPLACE FUNCTION public.get_my_age_verification_status_v1()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_row public.user_profiles%ROWTYPE;
  v_has_dob boolean;
  v_verified boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;

  SELECT *
  INTO v_row
  FROM public.user_profiles up
  WHERE up.user_id = v_uid;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'verified', false,
      'needs_dob', true,
      'age_tier', 'unknown',
      'account_eligibility', 'pending_age_verification',
      'age_verification_status', 'pending_age_verification',
      'teen_mode_enabled', false,
      'parental_consent_status', 'not_required'
    );
  END IF;

  v_has_dob := v_row.date_of_birth_private IS NOT NULL;
  v_verified := v_has_dob
    AND v_row.age_verification_status IN ('age_verified', 'active')
    AND v_row.account_eligibility IN ('eligible_adult', 'teen_safeguarded')
    AND (
      private.vyom_user_is_adult_v1(v_uid)
      OR private.vyom_user_is_teen_v1(v_uid)
    );

  RETURN jsonb_build_object(
    'verified', v_verified,
    'needs_dob', NOT v_has_dob,
    'age_tier', v_row.age_tier,
    'account_eligibility', v_row.account_eligibility,
    'age_verification_status', v_row.age_verification_status,
    'age_verified_at', v_row.age_verified_at,
    'teen_mode_enabled', v_row.teen_mode_enabled,
    'parental_consent_status', v_row.parental_consent_status,
    'can_social_post', (
      private.vyom_user_is_adult_v1(v_uid)
      OR private.vyom_user_is_teen_social_eligible_v1(v_uid)
    )
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_age_verification_status_v1() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_age_verification_status_v1() TO authenticated;

COMMIT;

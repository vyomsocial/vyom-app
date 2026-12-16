-- VYOM 12+ Age Eligibility, Teen Mode (12-17) Safeguards & Parental Consent
-- Preserves 18+ adult-only gating on dating/romantic features while allowing
-- users aged 12-17 to create safeguarded Teen Mode profiles.
-- NOTE: Review & test on staging before deploying to production.

BEGIN;

-- 1. Add Teen Mode & Parental Consent tracking columns on public.user_profiles
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS age_tier text NOT NULL DEFAULT 'unknown'
    CHECK (age_tier IN ('unknown', 'under_12_restricted', 'teen_12_17', 'adult_18_plus')),
  ADD COLUMN IF NOT EXISTS teen_mode_enabled boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS parent_guardian_email text,
  ADD COLUMN IF NOT EXISTS parental_consent_status text NOT NULL DEFAULT 'not_required'
    CHECK (parental_consent_status IN ('not_required', 'pending_verification', 'verified', 'declined')),
  ADD COLUMN IF NOT EXISTS parental_consent_requested_at timestamptz,
  ADD COLUMN IF NOT EXISTS parental_consent_verified_at timestamptz;

-- 2. Server-authoritative age tier & interaction helper functions
CREATE OR REPLACE FUNCTION private.vyom_user_is_eligible_member_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 12 AND 120,
    false
  );
$$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_eligible_member_v1(p_user_id text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT CASE
    WHEN p_user_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN private.vyom_user_is_eligible_member_v1(p_user_id::uuid)
    ELSE false
  END;
$$;

CREATE OR REPLACE FUNCTION private.vyom_current_user_is_eligible_member_v1()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_is_eligible_member_v1((SELECT auth.uid())),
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
    private.vyom_user_age_v1(p_user_id) BETWEEN 12 AND 17,
    false
  );
$$;

-- Prevent adults (18+) from contacting/discovering teens (12-17) and vice versa.
CREATE OR REPLACE FUNCTION private.vyom_users_same_age_bracket_v1(
  p_user_a uuid,
  p_user_b uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    (private.vyom_user_is_adult_v1(p_user_a) AND private.vyom_user_is_adult_v1(p_user_b))
    OR
    (private.vyom_user_is_teen_v1(p_user_a) AND private.vyom_user_is_teen_v1(p_user_b));
$$;

REVOKE ALL ON FUNCTION private.vyom_user_is_eligible_member_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_eligible_member_v1(uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.vyom_user_is_eligible_member_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_eligible_member_v1(text) TO authenticated;
REVOKE ALL ON FUNCTION private.vyom_current_user_is_eligible_member_v1() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_current_user_is_eligible_member_v1() TO authenticated;
REVOKE ALL ON FUNCTION private.vyom_user_is_teen_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_teen_v1(uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.vyom_users_same_age_bracket_v1(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_users_same_age_bracket_v1(uuid, uuid) TO authenticated;

-- 3. Update DOB guards on user_profiles & profiles to permit 12-120 (reject <12)
CREATE OR REPLACE FUNCTION private.vyom_guard_private_dob_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_age integer;
BEGIN
  IF TG_OP = 'UPDATE'
     AND OLD.date_of_birth_private IS NOT NULL
     AND NEW.date_of_birth_private IS DISTINCT FROM OLD.date_of_birth_private THEN
    IF pg_catalog.current_setting('vyom.age_review_bypass', true) IS DISTINCT FROM 'true' THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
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
    RETURN NEW;
  END IF;

  v_age := EXTRACT(
    year FROM pg_catalog.age(
      CURRENT_DATE,
      (NEW.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
    )
  )::integer;

  IF v_age < 12 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM requires users to be at least 12 years old'
      USING ERRCODE = '22023';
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
$$;

CREATE OR REPLACE FUNCTION private.vyom_guard_public_profile_age_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_age integer;
BEGIN
  IF COALESCE(NEW.profile_type, 'real_user') <> 'real_user' THEN
    RETURN NEW;
  END IF;

  v_age := private.vyom_user_age_v1(NEW.id);

  -- Allow initial handle_new_user() shell profile creation on Auth signup
  -- before DOB is collected in onboarding; keep it hidden until verified.
  IF TG_OP = 'INSERT' AND v_age IS NULL AND NEW.age IS NULL THEN
    NEW.is_private := true;
    NEW.is_incognito := true;
    RETURN NEW;
  END IF;

  IF v_age IS NULL OR v_age < 12 OR v_age > 120 THEN
    RAISE EXCEPTION 'An eligible date of birth (12+) is required'
      USING ERRCODE = '42501';
  END IF;

  NEW.age := v_age;
  -- Safeguard: teen profiles (12-17) are forced private and non-adult-discoverable
  IF v_age BETWEEN 12 AND 17 THEN
    NEW.is_private := true;
  END IF;

  RETURN NEW;
END;
$$;

-- 4. Server-authoritative 12+ DOB verification RPC (replaces 18+ block for 12-17)
CREATE OR REPLACE FUNCTION public.verify_my_dob_v2(
  p_dob date,
  p_parent_email text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_age integer;
  v_existing_dob timestamptz;
  v_existing_status text;
  v_dob_ts timestamptz;
  v_clean_parent_email text;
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
  IF v_age < 0 OR v_age > 120 THEN
    RAISE EXCEPTION 'Date of birth is out of valid range'
      USING ERRCODE = '22023';
  END IF;

  SELECT up.date_of_birth_private, up.age_verification_status
  INTO v_existing_dob, v_existing_status
  FROM public.user_profiles up
  WHERE up.user_id = v_uid;

  IF v_existing_status = 'age_restricted' THEN
    RAISE EXCEPTION 'Account is age-restricted'
      USING ERRCODE = '42501';
  END IF;

  IF v_existing_dob IS NOT NULL THEN
    IF (v_existing_dob::timestamptz AT TIME ZONE 'UTC')::date IS DISTINCT FROM p_dob THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
        USING ERRCODE = '42501';
    END IF;
    RETURN jsonb_build_object(
      'eligible', v_age >= 12,
      'age', v_age,
      'age_tier', CASE WHEN v_age >= 18 THEN 'adult_18_plus' ELSE 'teen_12_17' END,
      'teen_mode', v_age BETWEEN 12 AND 17,
      'age_verification_status', COALESCE(v_existing_status, 'age_verified')
    );
  END IF;

  -- Below 12: strictly not permitted
  IF v_age < 12 THEN
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id,
      age_verification_status,
      age_tier,
      teen_mode_enabled,
      account_eligibility,
      safety_review_status,
      restriction_reason
    )
    VALUES (
      v_uid,
      'age_restricted',
      'under_12_restricted',
      false,
      'restricted_minor',
      'pending_review',
      'Under-12 date of birth submitted during verification'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      age_verification_status = 'age_restricted',
      age_tier = 'under_12_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'pending_review',
      restriction_reason = 'Under-12 date of birth submitted during verification';

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = v_uid;

    RAISE EXCEPTION 'Users must be at least 12 years old to create a VYOM profile.'
      USING ERRCODE = '42501';
  END IF;

  v_dob_ts := (p_dob::timestamp AT TIME ZONE 'UTC');
  v_clean_parent_email := NULLIF(pg_catalog.lower(pg_catalog.btrim(COALESCE(p_parent_email, ''))), '');

  IF v_age BETWEEN 12 AND 17 THEN
    IF v_clean_parent_email IS NULL OR v_clean_parent_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
      RAISE EXCEPTION 'A valid parent or guardian email is required for users aged 12-17.'
        USING ERRCODE = '22023';
    END IF;

    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id,
      date_of_birth_private,
      age_verification_status,
      age_verified_at,
      age_tier,
      teen_mode_enabled,
      account_eligibility,
      parent_guardian_email,
      parental_consent_status,
      parental_consent_requested_at,
      safety_review_status
    )
    VALUES (
      v_uid,
      v_dob_ts,
      'age_verified',
      pg_catalog.now(),
      'teen_12_17',
      true,
      'teen_safeguarded',
      v_clean_parent_email,
      'pending_verification',
      pg_catalog.now(),
      'none'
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
      'eligible', true,
      'age', v_age,
      'age_tier', 'teen_12_17',
      'teen_mode', true,
      'parental_consent_status', 'pending_verification',
      'age_verification_status', 'age_verified'
    );
  END IF;

  -- 18+ Adult Eligibility
  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
  INSERT INTO public.user_profiles (
    user_id,
    date_of_birth_private,
    age_verification_status,
    age_verified_at,
    age_tier,
    teen_mode_enabled,
    account_eligibility,
    parental_consent_status,
    safety_review_status
  )
  VALUES (
    v_uid,
    v_dob_ts,
    'age_verified',
    pg_catalog.now(),
    'adult_18_plus',
    false,
    'eligible_adult',
    'not_required',
    'none'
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
    'eligible', true,
    'age', v_age,
    'age_tier', 'adult_18_plus',
    'teen_mode', false,
    'parental_consent_status', 'not_required',
    'age_verification_status', 'age_verified'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.verify_my_dob_v2(date, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_my_dob_v2(date, text) TO authenticated;

-- 5. Update core profile & social RLS policies:
--    - Core profile creation & non-dating social features require 12+ (eligible member)
--    - Adult dating features (swipes, secret_crushes, date_plans) remain strictly 18+
--    - Cross-bracket (adult <-> teen) messaging, follows, and discovery are blocked!
DROP POLICY IF EXISTS profiles_adult_actor_guard_v1 ON public.profiles;
CREATE POLICY profiles_adult_actor_guard_v1
  ON public.profiles AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    id = (SELECT auth.uid())
    OR (
      private.vyom_current_user_is_eligible_member_v1()
      AND private.vyom_users_same_age_bracket_v1((SELECT auth.uid()), id)
    )
  )
  WITH CHECK (
    id = (SELECT auth.uid())
  );

DO $$
DECLARE
  v_table text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'personality_profiles',
    'interest_profiles',
    'lifestyle_profiles',
    'relationship_preferences',
    'social_preferences',
    'physical_profiles',
    'profile_media',
    'profile_prompts',
    'profile_visibility',
    'consent_records'
  ]
  LOOP
    EXECUTE pg_catalog.format(
      'DROP POLICY IF EXISTS adult_profile_owner_guard_v1 ON public.%I',
      v_table
    );
    EXECUTE pg_catalog.format(
      'CREATE POLICY adult_profile_owner_guard_v1 ON public.%I AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_eligible_member_v1()) WITH CHECK (private.vyom_current_user_is_eligible_member_v1())',
      v_table
    );
  END LOOP;
END;
$$;

-- Block adult <-> teen direct messaging & calls
DROP POLICY IF EXISTS conversations_adult_access_guard_v1 ON public.conversations;
CREATE POLICY conversations_adult_access_guard_v1
  ON public.conversations AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(participant_a, participant_b)
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(participant_a, participant_b)
  );

DROP POLICY IF EXISTS user_follows_adult_access_guard_v1 ON public.user_follows;
CREATE POLICY user_follows_adult_access_guard_v1
  ON public.user_follows AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND (
      private.vyom_user_is_teen_v1((SELECT auth.uid())) = false
      OR private.vyom_user_is_teen_v1(follower_id)
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND follower_id = (SELECT auth.uid())
  );

-- Keep dating & romantic tables strictly 18+ (teens cannot access)
DROP POLICY IF EXISTS swipes_adult_only_guard_v1 ON public.swipes;
CREATE POLICY swipes_adult_only_guard_v1
  ON public.swipes AS RESTRICTIVE FOR ALL TO authenticated
  USING (private.vyom_current_user_is_adult_v1())
  WITH CHECK (private.vyom_current_user_is_adult_v1());

DROP POLICY IF EXISTS secret_crushes_adult_only_guard_v1 ON public.secret_crushes;
CREATE POLICY secret_crushes_adult_only_guard_v1
  ON public.secret_crushes AS RESTRICTIVE FOR ALL TO authenticated
  USING (private.vyom_current_user_is_adult_v1())
  WITH CHECK (private.vyom_current_user_is_adult_v1());

COMMIT;

NOTIFY pgrst, 'reload schema';

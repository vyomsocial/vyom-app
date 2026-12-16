-- Age verification state, server-side DOB verification RPC, underage
-- restriction enforcement, and child safety moderation support.

ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS age_verification_status text NOT NULL DEFAULT 'pending_age_verification',
  ADD COLUMN IF NOT EXISTS age_verified_at timestamptz,
  ADD COLUMN IF NOT EXISTS account_eligibility text NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS safety_review_status text NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS restriction_reason text;

DO $$
BEGIN
  ALTER TABLE public.user_profiles
    ADD CONSTRAINT user_profiles_age_verification_status_chk
    CHECK (
      age_verification_status IN (
        'pending_age_verification',
        'age_verified',
        'age_restricted',
        'suspended',
        'active'
      )
    );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END;
$$;

DO $$
BEGIN
  ALTER TABLE public.user_profiles
    ADD CONSTRAINT user_profiles_account_eligibility_chk
    CHECK (
      account_eligibility IN (
        'pending',
        'eligible_adult',
        'restricted_minor',
        'suspended'
      )
    );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END;
$$;

DO $$
BEGIN
  ALTER TABLE public.user_profiles
    ADD CONSTRAINT user_profiles_safety_review_status_chk
    CHECK (
      safety_review_status IN (
        'none',
        'pending_review',
        'reviewed',
        'escalated'
      )
    );
EXCEPTION
  WHEN duplicate_object THEN NULL;
END;
$$;

-- Backfill existing verified adult rows without modifying historical DOBs.
UPDATE public.user_profiles up
SET
  age_verification_status = 'age_verified',
  account_eligibility = 'eligible_adult',
  age_verified_at = COALESCE(up.age_verified_at, up.created_at, pg_catalog.now())
WHERE up.date_of_birth_private IS NOT NULL
  AND EXTRACT(
    year FROM pg_catalog.age(
      CURRENT_DATE,
      (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
    )
  ) BETWEEN 18 AND 120
  AND up.age_verification_status = 'pending_age_verification';

-- Update helper functions to require both valid 18+ DOB and eligible_adult state.
CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE((
    SELECT
      private.vyom_user_age_v1(up.user_id) BETWEEN 18 AND 120
      AND up.account_eligibility = 'eligible_adult'
      AND up.age_verification_status IN ('age_verified', 'active')
    FROM public.user_profiles up
    WHERE up.user_id = p_user_id
  ), false);
$$;

REVOKE ALL ON FUNCTION private.vyom_user_is_adult_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_adult_v1(uuid) TO authenticated;

-- Harden trigger on public.user_profiles so DOB and age status cannot be
-- mutated by non-admin clients to bypass restrictions.
CREATE OR REPLACE FUNCTION private.vyom_guard_private_dob_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_age integer;
  v_is_privileged boolean := (
    pg_catalog.current_setting('role', true) = 'service_role'
    OR COALESCE(pg_catalog.current_setting('vyom.age_review_bypass', true), '') = 'true'
  );
BEGIN
  IF TG_OP = 'UPDATE' AND NOT v_is_privileged THEN
    IF OLD.age_verification_status = 'age_restricted'
       OR OLD.account_eligibility = 'restricted_minor' THEN
      RAISE EXCEPTION 'Account is age-restricted; contact safety support for review'
        USING ERRCODE = '42501';
    END IF;
    IF OLD.date_of_birth_private IS NOT NULL
       AND NEW.date_of_birth_private IS DISTINCT FROM OLD.date_of_birth_private THEN
      RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
        USING ERRCODE = '42501';
    END IF;
    IF NEW.age_verification_status IS DISTINCT FROM OLD.age_verification_status
       OR NEW.account_eligibility IS DISTINCT FROM OLD.account_eligibility
       OR NEW.safety_review_status IS DISTINCT FROM OLD.safety_review_status THEN
      RAISE EXCEPTION 'Age verification status cannot be modified directly'
        USING ERRCODE = '42501';
    END IF;
  END IF;

  IF NEW.date_of_birth_private IS NULL THEN
    IF NEW.display_name IS NOT NULL OR NEW.gender IS NOT NULL
       OR NEW.pronouns IS NOT NULL OR NEW.headline IS NOT NULL
       OR NEW.bio IS NOT NULL OR NEW.short_bio IS NOT NULL
       OR NEW.personal_intro IS NOT NULL OR NEW.about_me IS NOT NULL
       OR NEW.things_i_enjoy IS NOT NULL OR NEW.personal_strengths IS NOT NULL
       OR NEW.what_makes_happy IS NOT NULL OR NEW.ideal_weekend IS NOT NULL
       OR NEW.what_people_know IS NOT NULL OR NEW.city IS NOT NULL
       OR NEW.state IS NOT NULL OR NEW.country IS NOT NULL
       OR NEW.hometown IS NOT NULL OR NEW.education IS NOT NULL
       OR NEW.profession IS NOT NULL OR NEW.industry IS NOT NULL
       OR NEW.job_title IS NOT NULL OR NEW.work_mode IS NOT NULL
       OR NEW.instagram_id IS NOT NULL
       OR pg_catalog.cardinality(COALESCE(NEW.languages, ARRAY[]::text[])) > 0 THEN
      RAISE EXCEPTION 'Complete the adult age check before saving profile details'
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

  IF v_age < 18 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM is restricted to adults aged 18 through 120'
      USING ERRCODE = '22023';
  END IF;

  IF NOT v_is_privileged OR NEW.account_eligibility = 'pending' THEN
    NEW.age_verification_status := 'age_verified';
    NEW.account_eligibility := 'eligible_adult';
    NEW.age_verified_at := COALESCE(NEW.age_verified_at, pg_catalog.now());
  END IF;

  RETURN NEW;
END;
$$;

-- Server-side DOB verification RPC (timezone-independent calendar date).
CREATE OR REPLACE FUNCTION public.verify_my_adult_dob_v1(p_dob date)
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
  IF v_age > 120 THEN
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
      'eligible', true,
      'age_verification_status', COALESCE(v_existing_status, 'age_verified')
    );
  END IF;

  IF v_age < 18 THEN
    PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
    INSERT INTO public.user_profiles (
      user_id,
      age_verification_status,
      account_eligibility,
      safety_review_status,
      restriction_reason
    )
    VALUES (
      v_uid,
      'age_restricted',
      'restricted_minor',
      'pending_review',
      'Underage date of birth submitted during verification'
    )
    ON CONFLICT (user_id) DO UPDATE SET
      age_verification_status = 'age_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'pending_review',
      restriction_reason = 'Underage date of birth submitted during verification';

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = v_uid;

    RAISE EXCEPTION 'VYOM is strictly 18+. Account restricted for age eligibility.'
      USING ERRCODE = '42501';
  END IF;

  v_dob_ts := (p_dob::timestamp AT TIME ZONE 'UTC');
  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);
  INSERT INTO public.user_profiles (
    user_id,
    date_of_birth_private,
    age_verification_status,
    age_verified_at,
    account_eligibility,
    safety_review_status
  )
  VALUES (
    v_uid,
    v_dob_ts,
    'age_verified',
    pg_catalog.now(),
    'eligible_adult',
    'none'
  )
  ON CONFLICT (user_id) DO UPDATE SET
    date_of_birth_private = EXCLUDED.date_of_birth_private,
    age_verification_status = 'age_verified',
    age_verified_at = COALESCE(public.user_profiles.age_verified_at, pg_catalog.now()),
    account_eligibility = 'eligible_adult';

  RETURN jsonb_build_object(
    'eligible', true,
    'age_verification_status', 'age_verified'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.verify_my_adult_dob_v1(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.verify_my_adult_dob_v1(date) TO authenticated;

-- Admin-only age restriction review RPC.
CREATE OR REPLACE FUNCTION public.admin_review_age_restriction_v1(
  p_user_id uuid,
  p_action text,
  p_reason text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.admin_has_permission('members.moderate') THEN
    RAISE EXCEPTION 'Unauthorized admin action'
      USING ERRCODE = '42501';
  END IF;

  IF p_user_id IS NULL OR p_action NOT IN ('confirm_restriction', 'suspend', 'clear_review') THEN
    RAISE EXCEPTION 'Invalid age review parameters'
      USING ERRCODE = '22023';
  END IF;

  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

  IF p_action = 'suspend' THEN
    UPDATE public.user_profiles
    SET
      age_verification_status = 'suspended',
      account_eligibility = 'suspended',
      safety_review_status = 'reviewed',
      restriction_reason = NULLIF(pg_catalog.btrim(p_reason), '')
    WHERE user_id = p_user_id;

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = p_user_id;
  ELSIF p_action = 'confirm_restriction' THEN
    UPDATE public.user_profiles
    SET
      age_verification_status = 'age_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'reviewed',
      restriction_reason = COALESCE(NULLIF(pg_catalog.btrim(p_reason), ''), 'Confirmed age restriction')
    WHERE user_id = p_user_id;

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = p_user_id;
  ELSE
    UPDATE public.user_profiles
    SET safety_review_status = 'reviewed'
    WHERE user_id = p_user_id;
  END IF;

  RETURN jsonb_build_object('ok', true, 'user_id', p_user_id, 'action', p_action);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_review_age_restriction_v1(uuid, text, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_age_restriction_v1(uuid, text, text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

-- Progressive Profile Completion & Simplified Signup Support
-- Safe, idempotent migration preserving all existing user data.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS mobile_number text,
  ADD COLUMN IF NOT EXISTS mobile_verified boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS relationship_intention text;

CREATE OR REPLACE FUNCTION public.calculate_profile_completion_v1(p_user_id uuid)
RETURNS integer
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_points integer := 0;
  v_prof record;
  v_up record;
  v_int record;
  v_pers record;
  v_rel record;
  v_prompts integer := 0;
BEGIN
  IF p_user_id IS NULL THEN
    RETURN 0;
  END IF;

  SELECT full_name, username, age, gender, city, profession, bio, avatar_url, mobile_number, mobile_verified, relationship_intention
  INTO v_prof
  FROM public.profiles
  WHERE id = p_user_id;

  SELECT display_name, date_of_birth_private, gender, city, profession, bio, short_bio
  INTO v_up
  FROM public.user_profiles
  WHERE user_id = p_user_id;

  -- 1. Basic Details (35 pts)
  IF NULLIF(btrim(COALESCE(v_up.display_name, v_prof.full_name, '')), '') IS NOT NULL
     AND lower(btrim(COALESCE(v_up.display_name, v_prof.full_name, ''))) <> 'vyom member' THEN
    v_points := v_points + 8;
  END IF;
  IF NULLIF(btrim(COALESCE(v_prof.username, '')), '') IS NOT NULL THEN
    v_points := v_points + 7;
  END IF;
  IF COALESCE(v_prof.age, 0) >= 18 OR v_up.date_of_birth_private IS NOT NULL THEN
    v_points := v_points + 8;
  END IF;
  IF NULLIF(btrim(COALESCE(v_up.gender, v_prof.gender, '')), '') IS NOT NULL THEN
    v_points := v_points + 4;
  END IF;
  IF NULLIF(btrim(COALESCE(v_prof.avatar_url, '')), '') IS NOT NULL THEN
    v_points := v_points + 5;
  END IF;
  IF COALESCE(v_prof.mobile_verified, false) = true THEN
    v_points := v_points + 3;
  ELSIF NULLIF(btrim(COALESCE(v_prof.mobile_number, '')), '') IS NOT NULL THEN
    v_points := v_points + 1;
  END IF;

  -- 2. About You (15 pts)
  IF char_length(btrim(COALESCE(v_up.bio, v_prof.bio, v_up.short_bio, ''))) >= 15 THEN
    v_points := v_points + 7;
  END IF;
  IF NULLIF(btrim(COALESCE(v_up.profession, v_prof.profession, '')), '') IS NOT NULL
     AND lower(btrim(COALESCE(v_up.profession, v_prof.profession, ''))) <> 'member' THEN
    v_points := v_points + 4;
  END IF;
  IF NULLIF(btrim(COALESCE(v_up.city, v_prof.city, '')), '') IS NOT NULL THEN
    v_points := v_points + 4;
  END IF;

  -- 3. Interests (20 pts)
  SELECT interests INTO v_int FROM public.interest_profiles WHERE user_id = p_user_id;
  IF v_int.interests IS NOT NULL THEN
    IF array_length(v_int.interests, 1) >= 5 THEN
      v_points := v_points + 20;
    ELSIF array_length(v_int.interests, 1) >= 3 THEN
      v_points := v_points + 14;
    ELSIF array_length(v_int.interests, 1) >= 1 THEN
      v_points := v_points + 7;
    END IF;
  END IF;

  -- 4. Personality (15 pts)
  SELECT energy_type, personal_values INTO v_pers FROM public.personality_profiles WHERE user_id = p_user_id;
  IF NULLIF(btrim(COALESCE(v_pers.energy_type, '')), '') IS NOT NULL THEN
    v_points := v_points + 8;
  END IF;
  IF v_pers.personal_values IS NOT NULL AND array_length(v_pers.personal_values, 1) >= 1 THEN
    v_points := v_points + 7;
  END IF;

  -- 5. Relationship Preferences & Prompts (15 pts)
  SELECT relationship_intention INTO v_rel FROM public.relationship_preferences WHERE user_id = p_user_id;
  IF NULLIF(btrim(COALESCE(v_rel.relationship_intention, v_prof.relationship_intention, '')), '') IS NOT NULL THEN
    v_points := v_points + 7;
  END IF;
  SELECT count(*)::integer INTO v_prompts
  FROM public.profile_prompts
  WHERE user_id = p_user_id AND NULLIF(btrim(answer), '') IS NOT NULL;
  IF v_prompts >= 2 THEN
    v_points := v_points + 8;
  ELSIF v_prompts = 1 THEN
    v_points := v_points + 4;
  END IF;

  RETURN LEAST(100, GREATEST(0, v_points));
END;
$$;

REVOKE ALL ON FUNCTION public.calculate_profile_completion_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.calculate_profile_completion_v1(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';

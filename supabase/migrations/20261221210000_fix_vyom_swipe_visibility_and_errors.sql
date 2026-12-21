-- Fix VYOM Swipe discovery & enable-dating failures caused by missing
-- `public.profile_visibility` rows on existing public adult accounts, while
-- preserving strict adult-only (18+) and privacy/incognito/block enforcement.

-- 1. Backfill default public visibility rows for existing non-private adult
--    accounts that do not yet have a `profile_visibility` row.
INSERT INTO public.profile_visibility (
  user_id,
  profile_visibility,
  discoverability,
  photo_visibility,
  age_visible,
  bio_visible,
  location_visible,
  profession_visible,
  interests_visible,
  compatibility_visible
)
SELECT
  p.id,
  'public',
  'everyone',
  'public',
  true,
  true,
  true,
  true,
  'visible',
  'visible'
FROM public.profiles p
JOIN public.user_profiles up ON up.user_id = p.id
WHERE up.age_tier = 'adult_18_plus'
  AND up.account_eligibility = 'eligible_adult'
  AND COALESCE(p.profile_type, 'real_user') = 'real_user'
  AND COALESCE(p.is_private, false) = false
  AND NOT EXISTS (
    SELECT 1 FROM public.profile_visibility pv WHERE pv.user_id = p.id
  )
ON CONFLICT (user_id) DO NOTHING;

-- 2. Update `vyom_swipe_ensure_trial_v1` to LEFT JOIN `profile_visibility`
CREATE OR REPLACE FUNCTION public.vyom_swipe_ensure_trial_v1()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_created_at timestamptz;
  v_entitlement public.user_entitlements%ROWTYPE;
  v_paid_active boolean;
  v_trial_active boolean;
  v_dating_enabled boolean := false;
  v_profile_discoverable boolean := false;
BEGIN
  IF v_user_id IS NULL
     OR NOT public.is_current_member_active()
     OR NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'An eligible adult account is required for VYOM Swipe'
      USING ERRCODE = '42501';
  END IF;
  SELECT u.created_at INTO v_created_at
  FROM auth.users u WHERE u.id = v_user_id;
  IF v_created_at IS NULL THEN
    RAISE EXCEPTION 'Account signup date is unavailable'
      USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.user_entitlements (
    user_id, tier, status, dating_trial_started_at, dating_trial_expires_at, dating_trial_grant_source
  )
  VALUES (
    v_user_id, 'free', 'inactive', v_created_at, v_created_at + interval '30 days', 'signup'
  )
  ON CONFLICT (user_id) DO UPDATE
  SET dating_trial_started_at = COALESCE(
        public.user_entitlements.dating_trial_started_at,
        EXCLUDED.dating_trial_started_at
      ),
      dating_trial_expires_at = COALESCE(
        public.user_entitlements.dating_trial_expires_at,
        EXCLUDED.dating_trial_expires_at
      ),
      dating_trial_grant_source = COALESCE(
        public.user_entitlements.dating_trial_grant_source,
        EXCLUDED.dating_trial_grant_source
      );

  INSERT INTO public.dating_trial_audit_logs (
    user_id, event_type, trial_started_at, trial_expires_at, grant_source
  )
  SELECT
    e.user_id,
    'trial_granted_signup',
    e.dating_trial_started_at,
    e.dating_trial_expires_at,
    COALESCE(e.dating_trial_grant_source, 'signup')
  FROM public.user_entitlements e
  WHERE e.user_id = v_user_id
    AND e.dating_trial_started_at IS NOT NULL
    AND e.dating_trial_expires_at IS NOT NULL
    AND COALESCE(e.dating_trial_grant_source, 'signup') = 'signup'
  ON CONFLICT (user_id, event_type) DO NOTHING;

  SELECT e.* INTO v_entitlement
  FROM public.user_entitlements e
  WHERE e.user_id = v_user_id;

  SELECT COALESCE(sp.dating_enabled, false)
  INTO v_dating_enabled
  FROM public.social_preferences sp
  WHERE sp.user_id = v_user_id;

  SELECT COALESCE(
    NOT COALESCE(p.is_private, false)
    AND NOT COALESCE(p.is_incognito, false)
    AND COALESCE(pv.profile_visibility, 'public') <> 'private'
    AND COALESCE(pv.discoverability, 'everyone') IN ('public', 'everyone'),
    false
  )
  INTO v_profile_discoverable
  FROM public.profiles p
  LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
  WHERE p.id = v_user_id;

  v_paid_active := COALESCE(v_entitlement.is_active, false)
    AND v_entitlement.status IN ('active', 'cancelled', 'grace_period')
    AND (v_entitlement.expires_at IS NULL OR v_entitlement.expires_at > pg_catalog.now());
  v_trial_active := NOT v_paid_active
    AND v_entitlement.dating_trial_expires_at > pg_catalog.now();

  RETURN pg_catalog.jsonb_build_object(
    'tier', v_entitlement.tier,
    'status', v_entitlement.status,
    'plan_active', v_paid_active,
    'trial_started_at', v_entitlement.dating_trial_started_at,
    'trial_expires_at', v_entitlement.dating_trial_expires_at,
    'trial_active', v_trial_active,
    'dating_enabled', v_dating_enabled,
    'profile_discoverable', v_profile_discoverable,
    'basic_swipes_free', true
  );
END;
$function$;

-- 3. Update `vyom_swipe_set_dating_enabled_v1` so non-private adults without a
--    `profile_visibility` row yet can enable Swipe discovery cleanly.
CREATE OR REPLACE FUNCTION public.vyom_swipe_set_dating_enabled_v1(p_enabled boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL
     OR p_enabled IS NULL
     OR NOT public.is_current_member_active()
     OR NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'An eligible adult account is required'
      USING ERRCODE = '42501';
  END IF;

  IF p_enabled THEN
    IF EXISTS (
      SELECT 1
      FROM public.profiles p
      LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
      WHERE p.id = v_user_id
        AND (
          COALESCE(p.is_private, false) = true
          OR COALESCE(pv.profile_visibility, 'public') = 'private'
          OR COALESCE(pv.discoverability, 'everyone') NOT IN ('public', 'everyone')
        )
    ) THEN
      RAISE EXCEPTION
        'Update profile privacy settings before enabling dating discovery'
        USING ERRCODE = '42501';
    END IF;

    INSERT INTO public.profile_visibility (
      user_id,
      profile_visibility,
      discoverability,
      photo_visibility,
      age_visible,
      bio_visible,
      location_visible,
      profession_visible,
      interests_visible,
      compatibility_visible
    )
    VALUES (
      v_user_id,
      'public',
      'everyone',
      'public',
      true,
      true,
      true,
      true,
      'visible',
      'visible'
    )
    ON CONFLICT (user_id) DO NOTHING;
  END IF;

  INSERT INTO public.social_preferences (user_id, dating_enabled)
  VALUES (v_user_id, p_enabled)
  ON CONFLICT (user_id)
  DO UPDATE SET dating_enabled = EXCLUDED.dating_enabled,
                updated_at = pg_catalog.now();
  RETURN true;
END;
$function$;

NOTIFY pgrst, 'reload schema';

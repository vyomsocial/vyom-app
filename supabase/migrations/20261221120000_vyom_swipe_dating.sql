BEGIN;

DO $$
BEGIN
  IF pg_catalog.to_regclass('public.profiles') IS NULL
     OR pg_catalog.to_regclass('public.user_profiles') IS NULL
     OR pg_catalog.to_regclass('public.profile_visibility') IS NULL
     OR pg_catalog.to_regclass('public.relationship_preferences') IS NULL
     OR pg_catalog.to_regclass('public.social_preferences') IS NULL
     OR pg_catalog.to_regclass('public.vyom_user_locations') IS NULL
     OR pg_catalog.to_regclass('public.user_entitlements') IS NULL
     OR pg_catalog.to_regclass('public.friend_requests') IS NULL
     OR pg_catalog.to_regclass('public.conversations') IS NULL
     OR pg_catalog.to_regclass('public.explore_user_controls') IS NULL
     OR pg_catalog.to_regclass('public.user_reports') IS NULL
     OR pg_catalog.to_regclass('public.interest_profiles') IS NULL
     OR pg_catalog.to_regclass('public.personality_profiles') IS NULL
     OR pg_catalog.to_regprocedure('private.vyom_current_user_is_adult_v1()') IS NULL
     OR pg_catalog.to_regprocedure('private.vyom_user_is_adult_v1(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('private.vyom_user_age_v1(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.vyom_pair_is_blocked_v1(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.vyom_lock_user_pair_v1(uuid,uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.vyom_can_message_user_v1(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.vyom_get_or_create_conversation(uuid)') IS NULL
     OR pg_catalog.to_regprocedure('public.is_current_member_active()') IS NULL THEN
    RAISE EXCEPTION
      'VYOM Swipe requires the existing adult eligibility, privacy, entitlement, block, and chat schema';
  END IF;
END;
$$;

ALTER TABLE public.user_entitlements
  ADD COLUMN IF NOT EXISTS dating_trial_started_at timestamptz,
  ADD COLUMN IF NOT EXISTS dating_trial_expires_at timestamptz,
  ADD COLUMN IF NOT EXISTS dating_trial_grant_source text,
  ADD COLUMN IF NOT EXISTS dating_trial_reminder_sent_at timestamptz;

ALTER TABLE public.user_entitlements
  DROP CONSTRAINT IF EXISTS user_entitlements_tier_check;
ALTER TABLE public.user_entitlements
  ADD CONSTRAINT user_entitlements_tier_check
  CHECK (tier IN (
    'free', 'premium', 'silver', 'gold', 'velvet_black',
    'plus', 'pro', 'elite'
  ));

CREATE TABLE IF NOT EXISTS public.dating_trial_audit_logs (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  event_type text NOT NULL CHECK (
    event_type IN ('trial_granted_signup', 'trial_granted_rollout', 'expiry_reminder_queued')
  ),
  trial_started_at timestamptz NOT NULL,
  trial_expires_at timestamptz NOT NULL,
  grant_source text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  UNIQUE (user_id, event_type)
);

ALTER TABLE public.dating_trial_audit_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.dating_trial_audit_logs FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.dating_trial_audit_logs TO service_role;

-- NOTE: Existing-user rollout grant is intentionally NOT executed automatically
-- during migration. Run public.vyom_grant_existing_adult_trials_v1(p_cutoff)
-- only after the rollout cutoff and eligibility query are approved.

CREATE TABLE public.vyom_swipe_actions (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  actor_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  action text NOT NULL CHECK (action IN ('like', 'pass')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT vyom_swipe_actions_no_self CHECK (actor_id <> target_id),
  CONSTRAINT vyom_swipe_actions_actor_target_key UNIQUE (actor_id, target_id)
);

CREATE INDEX vyom_swipe_actions_target_action_idx
  ON public.vyom_swipe_actions (target_id, action, actor_id);

CREATE TABLE public.vyom_swipe_matches (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  user_low uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  user_high uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'unmatched', 'blocked')),
  conversation_id text REFERENCES public.conversations(id) ON DELETE SET NULL,
  matched_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  ended_at timestamptz,
  ended_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  CONSTRAINT vyom_swipe_matches_canonical_pair CHECK (user_low < user_high),
  CONSTRAINT vyom_swipe_matches_pair_key UNIQUE (user_low, user_high)
);

CREATE INDEX vyom_swipe_matches_low_status_idx
  ON public.vyom_swipe_matches (user_low, status, matched_at DESC);
CREATE INDEX vyom_swipe_matches_high_status_idx
  ON public.vyom_swipe_matches (user_high, status, matched_at DESC);
CREATE INDEX vyom_swipe_matches_conversation_idx
  ON public.vyom_swipe_matches (conversation_id)
  WHERE conversation_id IS NOT NULL;

CREATE TABLE public.vyom_swipe_match_notifications (
  match_id uuid NOT NULL REFERENCES public.vyom_swipe_matches(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'processing', 'sent')),
  lease_id uuid,
  leased_at timestamptz,
  attempt_count integer NOT NULL DEFAULT 0 CHECK (attempt_count >= 0),
  last_error text,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  sent_at timestamptz,
  PRIMARY KEY (match_id, recipient_id)
);

ALTER TABLE public.vyom_swipe_actions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vyom_swipe_matches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vyom_swipe_match_notifications ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.vyom_swipe_actions FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.vyom_swipe_matches FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.vyom_swipe_match_notifications FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.vyom_swipe_actions TO authenticated;
GRANT SELECT ON TABLE public.vyom_swipe_matches TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vyom_swipe_actions TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vyom_swipe_matches TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vyom_swipe_match_notifications TO service_role;

CREATE POLICY vyom_swipe_actions_select_own
  ON public.vyom_swipe_actions FOR SELECT TO authenticated
  USING (
    actor_id = (SELECT auth.uid())
    AND public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1()
  );
CREATE POLICY vyom_swipe_matches_select_participant
  ON public.vyom_swipe_matches FOR SELECT TO authenticated
  USING (
    (user_low = (SELECT auth.uid()) OR user_high = (SELECT auth.uid()))
    AND status = 'active'
    AND public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1()
  );

CREATE OR REPLACE FUNCTION private.vyom_swipe_pair_distance_km_v1(
  p_user_a uuid,
  p_user_b uuid
)
RETURNS double precision
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT CASE
    WHEN COALESCE(pva.approximate_distance, true)
      AND COALESCE(pva.location_visible, true)
      AND COALESCE(pvb.approximate_distance, true)
      AND COALESCE(pvb.location_visible, true)
      AND la.user_id IS NOT NULL
      AND lb.user_id IS NOT NULL
    THEN 6371 * 2 * asin(least(1::double precision, sqrt(
      power(sin(radians(la.latitude - lb.latitude) / 2), 2)
      + cos(radians(lb.latitude)) * cos(radians(la.latitude))
      * power(sin(radians(la.longitude - lb.longitude) / 2), 2)
    )))
    ELSE NULL
  END
  FROM (SELECT p_user_a AS user_id) a
  LEFT JOIN public.profile_visibility pva ON pva.user_id = a.user_id
  LEFT JOIN public.vyom_user_locations la ON la.user_id = a.user_id
  LEFT JOIN public.profile_visibility pvb ON pvb.user_id = p_user_b
  LEFT JOIN public.vyom_user_locations lb ON lb.user_id = p_user_b;
$$;

CREATE OR REPLACE FUNCTION private.vyom_swipe_pair_eligible_v1(
  p_user_a uuid,
  p_user_b uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    p_user_a IS NOT NULL
    AND p_user_b IS NOT NULL
    AND p_user_a <> p_user_b
    AND private.vyom_user_is_adult_v1(p_user_a)
    AND private.vyom_user_is_adult_v1(p_user_b)
    AND EXISTS (
      SELECT 1
      FROM public.profiles pa
      JOIN auth.users ua ON ua.id = pa.id AND ua.deleted_at IS NULL
      JOIN public.profile_visibility pva ON pva.user_id = pa.id
      JOIN public.social_preferences spa ON spa.user_id = pa.id
      JOIN public.relationship_preferences rpa ON rpa.user_id = pa.id
      JOIN public.user_profiles upa ON upa.user_id = pa.id
      WHERE pa.id = p_user_a
        AND COALESCE(pa.profile_type, 'real_user') = 'real_user'
        AND COALESCE(pa.is_suspended, false) = false
        AND COALESCE(pa.is_incognito, false) = false
        AND COALESCE(pa.is_private, false) = false
        AND COALESCE(upa.safety_review_status, 'none') <> 'escalated'
        AND COALESCE(pva.profile_visibility, 'connections') <> 'private'
        AND COALESCE(pva.discoverability, 'everyone') IN ('public', 'everyone')
        AND spa.dating_enabled IS TRUE
    )
    AND EXISTS (
      SELECT 1
      FROM public.profiles pb
      JOIN auth.users ub ON ub.id = pb.id AND ub.deleted_at IS NULL
      JOIN public.profile_visibility pvb ON pvb.user_id = pb.id
      JOIN public.social_preferences spb ON spb.user_id = pb.id
      JOIN public.relationship_preferences rpb ON rpb.user_id = pb.id
      JOIN public.user_profiles upb ON upb.user_id = pb.id
      WHERE pb.id = p_user_b
        AND COALESCE(pb.profile_type, 'real_user') = 'real_user'
        AND COALESCE(pb.is_suspended, false) = false
        AND COALESCE(pb.is_incognito, false) = false
        AND COALESCE(pb.is_private, false) = false
        AND COALESCE(upb.safety_review_status, 'none') <> 'escalated'
        AND COALESCE(pvb.profile_visibility, 'connections') <> 'private'
        AND COALESCE(pvb.discoverability, 'everyone') IN ('public', 'everyone')
        AND spb.dating_enabled IS TRUE
    )
    AND private.vyom_user_age_v1(p_user_b) BETWEEN (
      SELECT rpa.preferred_age_min
      FROM public.relationship_preferences rpa WHERE rpa.user_id = p_user_a
    ) AND (
      SELECT rpa.preferred_age_max
      FROM public.relationship_preferences rpa WHERE rpa.user_id = p_user_a
    )
    AND private.vyom_user_age_v1(p_user_a) BETWEEN (
      SELECT rpb.preferred_age_min
      FROM public.relationship_preferences rpb WHERE rpb.user_id = p_user_b
    ) AND (
      SELECT rpb.preferred_age_max
      FROM public.relationship_preferences rpb WHERE rpb.user_id = p_user_b
    )
    AND (
      NOT EXISTS (
        SELECT 1
        FROM public.relationship_preferences rpa,
             public.user_profiles upb,
             public.profiles pb
        WHERE rpa.user_id = p_user_a
          AND upb.user_id = p_user_b
          AND pb.id = p_user_b
          AND pg_catalog.cardinality(rpa.preferred_genders) > 0
          AND NOT EXISTS (
            SELECT 1
            FROM pg_catalog.unnest(rpa.preferred_genders) AS g(value)
            WHERE pg_catalog.lower(pg_catalog.btrim(g.value)) IN (
                'open to all genders', 'all genders', 'everyone'
              )
              OR CASE pg_catalog.lower(pg_catalog.btrim(g.value))
                WHEN 'women' THEN 'woman'
                WHEN 'men' THEN 'man'
                WHEN 'non-binary people' THEN 'non-binary'
                ELSE pg_catalog.lower(pg_catalog.btrim(g.value))
              END = pg_catalog.lower(pg_catalog.btrim(
                COALESCE(upb.gender, to_jsonb(pb)->>'gender', '')
              ))
          )
      )
    )
    AND (
      NOT EXISTS (
        SELECT 1
        FROM public.relationship_preferences rpb,
             public.user_profiles upa,
             public.profiles pa
        WHERE rpb.user_id = p_user_b
          AND upa.user_id = p_user_a
          AND pa.id = p_user_a
          AND pg_catalog.cardinality(rpb.preferred_genders) > 0
          AND NOT EXISTS (
            SELECT 1
            FROM pg_catalog.unnest(rpb.preferred_genders) AS g(value)
            WHERE pg_catalog.lower(pg_catalog.btrim(g.value)) IN (
                'open to all genders', 'all genders', 'everyone'
              )
              OR CASE pg_catalog.lower(pg_catalog.btrim(g.value))
                WHEN 'women' THEN 'woman'
                WHEN 'men' THEN 'man'
                WHEN 'non-binary people' THEN 'non-binary'
                ELSE pg_catalog.lower(pg_catalog.btrim(g.value))
              END = pg_catalog.lower(pg_catalog.btrim(
                COALESCE(upa.gender, to_jsonb(pa)->>'gender', '')
              ))
          )
      )
    )
    AND (
      private.vyom_swipe_pair_distance_km_v1(p_user_a, p_user_b) IS NULL
      OR private.vyom_swipe_pair_distance_km_v1(p_user_a, p_user_b) <= LEAST(
        (SELECT preferred_distance_km FROM public.relationship_preferences WHERE user_id = p_user_a),
        (SELECT preferred_distance_km FROM public.relationship_preferences WHERE user_id = p_user_b)
      )
    )
    AND NOT public.vyom_pair_is_blocked_v1(p_user_b)
    AND NOT EXISTS (
      SELECT 1 FROM public.user_reports r
      WHERE r.status = 'open'
        AND (
          (r.reporter_id = p_user_a AND r.reported_user_id = p_user_b)
          OR (r.reporter_id = p_user_b AND r.reported_user_id = p_user_a)
          OR r.reported_user_id = p_user_b
        )
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.friend_requests fr
      WHERE fr.status = 'accepted'
        AND (
          (fr.requester_id = p_user_a AND fr.recipient_id = p_user_b)
          OR (fr.requester_id = p_user_b AND fr.recipient_id = p_user_a)
        )
    ),
    false
  );
$$;

CREATE OR REPLACE FUNCTION private.vyom_swipe_profile_card_v1(
  p_viewer_id uuid,
  p_target_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile jsonb;
  v_display_name text;
  v_bio text;
  v_city text;
  v_profession text;
  v_photo text;
  v_age integer;
  v_tags jsonb := '[]'::jsonb;
  v_personality jsonb := '{}'::jsonb;
  v_intention text;
  v_distance integer;
  v_photo_visibility text := 'connections';
  v_age_visible boolean := false;
  v_bio_visible boolean := false;
  v_location_visible boolean := false;
  v_profession_visible boolean := false;
  v_interests_visible text := 'connections';
  v_compatibility_visible text := 'connections';
BEGIN
  SELECT to_jsonb(p)
  INTO v_profile
  FROM public.profiles p
  WHERE p.id = p_target_id
    AND COALESCE(p.is_suspended, false) = false;
  IF v_profile IS NULL THEN
    RETURN NULL;
  END IF;

  SELECT
    COALESCE(pv.photo_visibility, 'connections'),
    COALESCE(pv.age_visible, false),
    COALESCE(pv.bio_visible, false),
    COALESCE(pv.location_visible, false),
    COALESCE(pv.profession_visible, false),
    COALESCE(pv.interests_visible, 'connections'),
    COALESCE(pv.compatibility_visible, 'connections')
  INTO v_photo_visibility, v_age_visible, v_bio_visible,
       v_location_visible, v_profession_visible,
       v_interests_visible, v_compatibility_visible
  FROM public.profile_visibility pv
  WHERE pv.user_id = p_target_id;

  SELECT
    up.display_name,
    CASE WHEN v_bio_visible THEN COALESCE(up.bio, up.short_bio) END,
    CASE WHEN v_location_visible THEN up.city END,
    CASE WHEN v_profession_visible THEN up.profession END
  INTO v_display_name, v_bio, v_city, v_profession
  FROM public.user_profiles up
  WHERE up.user_id = p_target_id;

  IF v_photo_visibility IN ('public', 'everyone') THEN
    v_photo := NULLIF(v_profile->>'avatar_url', '');
  END IF;
  IF v_age_visible THEN
    v_age := private.vyom_user_age_v1(p_target_id);
  END IF;
  IF v_interests_visible IN ('visible', 'everyone') THEN
    SELECT pg_catalog.to_jsonb(ip.interests)
    INTO v_tags
    FROM public.interest_profiles ip
    WHERE ip.user_id = p_target_id;
  END IF;
  IF v_compatibility_visible IN ('visible', 'everyone') THEN
    SELECT pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'energy_type', pp.energy_type,
      'communication_style', pp.communication_style,
      'social_energy', pp.social_energy
    ))
    INTO v_personality
    FROM public.personality_profiles pp
    WHERE pp.user_id = p_target_id;
    SELECT rp.relationship_intention
    INTO v_intention
    FROM public.relationship_preferences rp
    WHERE rp.user_id = p_target_id;
  END IF;
  v_distance := CASE
    WHEN private.vyom_swipe_pair_distance_km_v1(p_viewer_id, p_target_id) IS NULL
    THEN NULL
    ELSE GREATEST(
      5,
      pg_catalog.ceil(
        private.vyom_swipe_pair_distance_km_v1(p_viewer_id, p_target_id) / 5
      )::integer * 5
    )
  END;

  RETURN pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'id', p_target_id,
    'name', COALESCE(
      NULLIF(pg_catalog.btrim(v_display_name), ''),
      NULLIF(pg_catalog.btrim(v_profile->>'first_name'), ''),
      NULLIF(pg_catalog.btrim(v_profile->>'full_name'), ''),
      'VYOM member'
    ),
    'username', NULLIF(v_profile->>'username', ''),
    'photo_url', v_photo,
    'age', v_age,
    'bio', v_bio,
    'city', v_city,
    'profession', v_profession,
    'distance_km', v_distance,
    'interests', COALESCE(v_tags, '[]'::jsonb),
    'personality', COALESCE(v_personality, '{}'::jsonb),
    'relationship_intention', v_intention
  ));
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_ensure_trial_v1()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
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
    AND COALESCE(pv.profile_visibility, 'connections') <> 'private'
    AND pv.discoverability IN ('public', 'everyone'),
    false
  )
  INTO v_profile_discoverable
  FROM public.profiles p
  JOIN public.profile_visibility pv ON pv.user_id = p.id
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
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_set_dating_enabled_v1(
  p_enabled boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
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
  IF p_enabled AND NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    JOIN public.profile_visibility pv ON pv.user_id = p.id
    WHERE p.id = v_user_id
      AND COALESCE(p.is_private, false) = false
      AND COALESCE(pv.profile_visibility, 'connections') <> 'private'
      AND pv.discoverability IN ('public', 'everyone')
  ) THEN
    RAISE EXCEPTION
      'Update profile privacy settings before enabling dating discovery'
      USING ERRCODE = '42501';
  END IF;
  INSERT INTO public.social_preferences (user_id, dating_enabled)
  VALUES (v_user_id, p_enabled)
  ON CONFLICT (user_id)
  DO UPDATE SET dating_enabled = EXCLUDED.dating_enabled,
                updated_at = pg_catalog.now();
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_candidates_v1(
  p_limit integer DEFAULT 12,
  p_after_created_at timestamptz DEFAULT NULL,
  p_after_id uuid DEFAULT NULL
)
RETURNS TABLE(profile jsonb, created_at timestamptz, profile_id uuid)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  PERFORM public.vyom_swipe_ensure_trial_v1();
  IF p_limit IS NULL OR p_limit < 1 OR p_limit > 50
     OR ((p_after_created_at IS NULL) <> (p_after_id IS NULL)) THEN
    RAISE EXCEPTION 'Invalid Swipe page request' USING ERRCODE = '22023';
  END IF;

  RETURN QUERY
  SELECT
    private.vyom_swipe_profile_card_v1(v_user_id, p.id),
    p.created_at,
    p.id
  FROM public.profiles p
  WHERE p.id <> v_user_id
    AND COALESCE(p.profile_type, 'real_user') = 'real_user'
    AND private.vyom_swipe_pair_eligible_v1(v_user_id, p.id)
    AND (p_after_created_at IS NULL OR (p.created_at, p.id) < (p_after_created_at, p_after_id))
    AND NOT EXISTS (
      SELECT 1 FROM public.vyom_swipe_actions s
      WHERE s.actor_id = v_user_id AND s.target_id = p.id
    )
    AND NOT EXISTS (
      SELECT 1 FROM public.vyom_swipe_matches m
      WHERE m.user_low = LEAST(v_user_id, p.id)
        AND m.user_high = GREATEST(v_user_id, p.id)
    )
  ORDER BY p.created_at DESC, p.id DESC
  LIMIT p_limit;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_record_v1(
  p_target_id uuid,
  p_action text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_low uuid;
  v_high uuid;
  v_match_id uuid;
  v_conversation_id text;
  v_existing_action text;
BEGIN
  PERFORM public.vyom_swipe_ensure_trial_v1();
  IF p_action IS NULL OR p_action NOT IN ('like', 'pass') OR p_target_id IS NULL
     OR p_target_id = v_user_id THEN
    RAISE EXCEPTION 'Invalid Swipe action' USING ERRCODE = '22023';
  END IF;
  v_low := LEAST(v_user_id, p_target_id);
  v_high := GREATEST(v_user_id, p_target_id);
  PERFORM public.vyom_lock_user_pair_v1(v_user_id, p_target_id);

  SELECT s.action INTO v_existing_action
  FROM public.vyom_swipe_actions s
  WHERE s.actor_id = v_user_id AND s.target_id = p_target_id;
  IF FOUND THEN
    SELECT m.id, m.conversation_id INTO v_match_id, v_conversation_id
    FROM public.vyom_swipe_matches m
    WHERE m.user_low = v_low AND m.user_high = v_high AND m.status = 'active';
    RETURN pg_catalog.jsonb_build_object(
      'status', CASE WHEN v_match_id IS NULL THEN 'duplicate' ELSE 'matched' END,
      'match_id', v_match_id,
      'conversation_id', v_conversation_id,
      'new_match', false
    );
  END IF;
  IF NOT private.vyom_swipe_pair_eligible_v1(v_user_id, p_target_id)
     OR EXISTS (
       SELECT 1 FROM public.vyom_swipe_matches m
       WHERE m.user_low = v_low AND m.user_high = v_high
     ) THEN
    RAISE EXCEPTION 'This profile is no longer available for Swipe'
      USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.vyom_swipe_actions (actor_id, target_id, action)
  VALUES (v_user_id, p_target_id, p_action);

  IF p_action <> 'like' OR NOT EXISTS (
    SELECT 1 FROM public.vyom_swipe_actions s
    WHERE s.actor_id = p_target_id
      AND s.target_id = v_user_id
      AND s.action = 'like'
  ) THEN
    RETURN pg_catalog.jsonb_build_object('status', p_action);
  END IF;

  INSERT INTO public.friend_requests (requester_id, recipient_id, status)
  VALUES (v_user_id, p_target_id, 'accepted')
  ON CONFLICT (requester_id, recipient_id)
  DO UPDATE SET status = 'accepted', updated_at = pg_catalog.now();
  v_conversation_id := public.vyom_get_or_create_conversation(p_target_id);

  INSERT INTO public.vyom_swipe_matches (
    user_low, user_high, conversation_id
  )
  VALUES (v_low, v_high, v_conversation_id)
  RETURNING id INTO v_match_id;

  INSERT INTO public.vyom_swipe_match_notifications (match_id, recipient_id)
  VALUES (v_match_id, v_user_id), (v_match_id, p_target_id)
  ON CONFLICT (match_id, recipient_id) DO NOTHING;

  RETURN pg_catalog.jsonb_build_object(
    'status', 'matched',
    'match_id', v_match_id,
    'conversation_id', v_conversation_id,
    'new_match', true
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_matches_v1()
RETURNS TABLE(
  match_id uuid,
  profile jsonb,
  conversation_id text,
  matched_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  PERFORM public.vyom_swipe_ensure_trial_v1();
  RETURN QUERY
  SELECT
    m.id,
    private.vyom_swipe_profile_card_v1(
      v_user_id,
      CASE WHEN m.user_low = v_user_id THEN m.user_high ELSE m.user_low END
    ),
    m.conversation_id,
    m.matched_at
  FROM public.vyom_swipe_matches m
  WHERE m.status = 'active'
    AND (m.user_low = v_user_id OR m.user_high = v_user_id)
    AND NOT public.vyom_pair_is_blocked_v1(
      CASE WHEN m.user_low = v_user_id THEN m.user_high ELSE m.user_low END
    )
  ORDER BY m.matched_at DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_pending_notifications_v1()
RETURNS SETOF uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  PERFORM public.vyom_swipe_ensure_trial_v1();
  RETURN QUERY
  SELECT DISTINCT n.match_id
  FROM public.vyom_swipe_match_notifications n
  JOIN public.vyom_swipe_matches m ON m.id = n.match_id
  WHERE n.recipient_id = v_user_id
    AND m.status = 'active'
    AND (
      n.status = 'pending'
      OR (
        n.status = 'processing'
        AND n.leased_at < pg_catalog.now() - interval '2 minutes'
      )
    )
  ORDER BY n.match_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_swipe_unmatch_v1(p_match_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_low uuid;
  v_high uuid;
BEGIN
  IF v_user_id IS NULL OR NOT public.is_current_member_active()
     OR NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'An eligible adult account is required'
      USING ERRCODE = '42501';
  END IF;
  UPDATE public.vyom_swipe_matches m
  SET status = 'unmatched', ended_at = pg_catalog.now(), ended_by = v_user_id
  WHERE m.id = p_match_id
    AND m.status = 'active'
    AND (m.user_low = v_user_id OR m.user_high = v_user_id)
  RETURNING m.user_low, m.user_high INTO v_low, v_high;
  IF NOT FOUND THEN
    RETURN false;
  END IF;
  DELETE FROM public.friend_requests fr
  WHERE fr.status = 'accepted'
    AND (
      (fr.requester_id = v_low AND fr.recipient_id = v_high)
      OR (fr.requester_id = v_high AND fr.recipient_id = v_low)
    );
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION private.vyom_swipe_mark_blocked_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NEW.control = 'block' THEN
    UPDATE public.vyom_swipe_matches m
    SET status = 'blocked', ended_at = pg_catalog.now(), ended_by = NEW.user_id
    WHERE m.status = 'active'
      AND m.user_low = LEAST(NEW.user_id, NEW.target_user_id)
      AND m.user_high = GREATEST(NEW.user_id, NEW.target_user_id);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS vyom_swipe_match_block_guard ON public.explore_user_controls;
CREATE TRIGGER vyom_swipe_match_block_guard
  AFTER INSERT OR UPDATE OF control ON public.explore_user_controls
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_swipe_mark_blocked_v1();

CREATE OR REPLACE FUNCTION public.vyom_claim_swipe_match_notification_v1(
  p_match_id uuid,
  p_recipient_id uuid,
  p_lease_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role is required'
      USING ERRCODE = '42501';
  END IF;
  UPDATE public.vyom_swipe_match_notifications n
  SET status = 'processing',
      lease_id = p_lease_id,
      leased_at = pg_catalog.now(),
      attempt_count = attempt_count + 1,
      last_error = NULL
  FROM public.vyom_swipe_matches m
  WHERE n.match_id = p_match_id
    AND n.recipient_id = p_recipient_id
    AND n.match_id = m.id
    AND m.status = 'active'
    AND n.status <> 'sent'
    AND (
      n.status = 'pending'
      OR n.leased_at < pg_catalog.now() - interval '2 minutes'
    );
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_finish_swipe_match_notification_v1(
  p_match_id uuid,
  p_recipient_id uuid,
  p_lease_id uuid,
  p_sent boolean,
  p_error text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role is required'
      USING ERRCODE = '42501';
  END IF;
  UPDATE public.vyom_swipe_match_notifications
  SET status = CASE WHEN p_sent THEN 'sent' ELSE 'pending' END,
      sent_at = CASE WHEN p_sent THEN pg_catalog.now() ELSE NULL END,
      lease_id = NULL,
      leased_at = NULL,
      last_error = CASE WHEN p_sent THEN NULL ELSE left(COALESCE(p_error, 'delivery_failed'), 120) END
  WHERE match_id = p_match_id
    AND recipient_id = p_recipient_id
    AND status = 'processing'
    AND lease_id = p_lease_id;
  RETURN FOUND;
END;
$$;

-- A Swipe unmatch must revoke the chat authorization that was created for its match,
-- while preserving verified same-social-bracket teen chat from 20261218184308.
CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(p_other_user_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_user_private boolean;
  v_other_private boolean;
  v_other_is_legacy_barg boolean := false;
BEGIN
  IF v_user_id IS NULL OR p_other_user_id IS NULL OR p_other_user_id = v_user_id
     OR NOT public.is_current_member_active()
     OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
    RETURN false;
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.vyom_swipe_matches m
    WHERE m.user_low = LEAST(v_user_id, p_other_user_id)
      AND m.user_high = GREATEST(v_user_id, p_other_user_id)
      AND m.status <> 'active'
      AND m.conversation_id IS NOT NULL
  ) THEN
    RETURN false;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = v_user_id AND COALESCE(p.is_suspended, false) = false
  ) OR NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = p_other_user_id AND COALESCE(p.is_suspended, false) = false
  ) THEN
    RETURN false;
  END IF;
  SELECT (
    p.barg_user_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p.id)
  )
  INTO v_other_is_legacy_barg
  FROM public.profiles p WHERE p.id = p_other_user_id;
  IF v_other_is_legacy_barg THEN
    IF NOT private.vyom_user_is_adult_v1(v_user_id) THEN
      RETURN false;
    END IF;
  ELSIF NOT private.vyom_users_same_social_bracket_v1(v_user_id, p_other_user_id) THEN
    RETURN false;
  END IF;
  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1 FROM public.profile_visibility pv
        WHERE pv.user_id = p.id AND pv.profile_visibility = 'private'
      )
  INTO v_user_private
  FROM public.profiles p WHERE p.id = v_user_id;
  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1 FROM public.profile_visibility pv
        WHERE pv.user_id = p.id AND pv.profile_visibility = 'private'
      )
  INTO v_other_private
  FROM public.profiles p WHERE p.id = p_other_user_id;
  IF NOT v_user_private AND NOT v_other_private THEN RETURN true; END IF;
  RETURN EXISTS (
    SELECT 1 FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_user_id AND fr.recipient_id = p_other_user_id)
        OR (fr.requester_id = p_other_user_id AND fr.recipient_id = v_user_id)
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_grant_existing_adult_trials_v1(
  p_cutoff timestamptz
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_count integer := 0;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_cutoff IS NULL THEN
    RAISE EXCEPTION 'Rollout cutoff timestamp is required'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.user_entitlements (user_id, tier, status)
  SELECT p.id, 'free', 'inactive'
  FROM public.profiles p
  JOIN auth.users u ON u.id = p.id AND u.deleted_at IS NULL
  WHERE u.created_at <= p_cutoff
    AND private.vyom_user_is_adult_v1(p.id)
  ON CONFLICT (user_id) DO NOTHING;

  WITH granted AS (
    UPDATE public.user_entitlements e
    SET dating_trial_started_at = pg_catalog.transaction_timestamp(),
        dating_trial_expires_at = pg_catalog.transaction_timestamp() + interval '30 days',
        dating_trial_grant_source = 'rollout_cutoff'
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id AND u.deleted_at IS NULL
    WHERE e.user_id = p.id
      AND u.created_at <= p_cutoff
      AND private.vyom_user_is_adult_v1(p.id)
      AND e.dating_trial_started_at IS NULL
    RETURNING e.user_id, e.dating_trial_started_at, e.dating_trial_expires_at
  )
  INSERT INTO public.dating_trial_audit_logs (
    user_id, event_type, trial_started_at, trial_expires_at, grant_source
  )
  SELECT g.user_id, 'trial_granted_rollout', g.dating_trial_started_at, g.dating_trial_expires_at, 'rollout_cutoff'
  FROM granted g
  ON CONFLICT (user_id, event_type) DO NOTHING;

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_grant_existing_adult_trials_v1(timestamptz)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_grant_existing_adult_trials_v1(timestamptz)
  TO service_role;

REVOKE ALL ON FUNCTION private.vyom_swipe_pair_distance_km_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.vyom_swipe_pair_eligible_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.vyom_swipe_profile_card_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.vyom_swipe_mark_blocked_v1()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_swipe_ensure_trial_v1()
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_set_dating_enabled_v1(boolean)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_candidates_v1(integer, timestamptz, uuid)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_record_v1(uuid, text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_matches_v1()
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_pending_notifications_v1()
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_swipe_unmatch_v1(uuid)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_claim_swipe_match_notification_v1(uuid, uuid, uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_finish_swipe_match_notification_v1(uuid, uuid, uuid, boolean, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_ensure_trial_v1() TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_set_dating_enabled_v1(boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_candidates_v1(integer, timestamptz, uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_record_v1(uuid, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_matches_v1() TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_pending_notifications_v1() TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_swipe_unmatch_v1(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_claim_swipe_match_notification_v1(uuid, uuid, uuid) TO service_role;
GRANT EXECUTE ON FUNCTION public.vyom_finish_swipe_match_notification_v1(uuid, uuid, uuid, boolean, text) TO service_role;
REVOKE ALL ON FUNCTION public.vyom_can_message_user_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_message_user_v1(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;

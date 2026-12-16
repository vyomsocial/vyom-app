-- Batch 2: Authorization, RLS hardening, lock-free messaging read path, and Discover pagination index.
-- Forward-only, backward-compatible migration.

-- 1. Community join requests: prevent self-approval and status forgery (P0-01, P1-05)
DROP POLICY IF EXISTS community_join_requests_insert
  ON public.community_join_requests;
CREATE POLICY community_join_requests_insert
  ON public.community_join_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (
      request_type = 'application'
      AND user_id = (SELECT auth.uid())
      AND status = 'pending'
    )
    OR (
      request_type = 'invitation'
      AND invited_by = (SELECT auth.uid())
      AND status = 'pending'
      AND EXISTS (
        SELECT 1
        FROM public.community_members cm
        WHERE cm.community_id = community_join_requests.community_id
          AND cm.user_id = (SELECT auth.uid())
          AND cm.status = 'active'
          AND cm.role IN ('admin', 'owner', 'moderator')
      )
    )
  );

DROP POLICY IF EXISTS community_join_requests_update
  ON public.community_join_requests;
DROP POLICY IF EXISTS community_join_requests_applicant_cancel
  ON public.community_join_requests;
CREATE POLICY community_join_requests_applicant_cancel
  ON public.community_join_requests
  FOR UPDATE
  TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    AND request_type = 'application'
    AND status = 'pending'
  )
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND request_type = 'application'
    AND status = 'cancelled'
  );

DROP POLICY IF EXISTS community_join_requests_admin_update
  ON public.community_join_requests;
CREATE POLICY community_join_requests_admin_update
  ON public.community_join_requests
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
    AND status IN ('pending', 'accepted', 'rejected', 'cancelled')
  );

-- 2. User follows: revoke UPDATE and enforce block + private-profile rules on INSERT (P1-06)
REVOKE UPDATE ON TABLE public.user_follows FROM authenticated;
DROP POLICY IF EXISTS user_follows_update_own ON public.user_follows;

DROP POLICY IF EXISTS user_follows_insert_own ON public.user_follows;
CREATE POLICY user_follows_insert_own
  ON public.user_follows
  FOR INSERT
  TO authenticated
  WITH CHECK (
    follower_id = (SELECT auth.uid())
    AND target_id <> (SELECT auth.uid())::text
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = (SELECT auth.uid()) AND c.target_user_id::text = target_id)
          OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id::text = target_id)
        )
    )
    AND (
      NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id::text = target_id
      )
      OR EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id::text = target_id
          AND COALESCE(p.is_suspended, false) = false
          AND (
            (
              COALESCE(p.is_private, false) = false
              AND NOT EXISTS (
                SELECT 1
                FROM public.profile_visibility pv
                WHERE pv.user_id = p.id
                  AND pv.profile_visibility = 'private'
              )
            )
            OR EXISTS (
              SELECT 1
              FROM public.friend_requests fr
              WHERE fr.status = 'accepted'
                AND (
                  (fr.requester_id = (SELECT auth.uid()) AND fr.recipient_id = p.id)
                  OR (fr.recipient_id = (SELECT auth.uid()) AND fr.requester_id = p.id)
                )
            )
          )
      )
    )
  );

-- 3. Messaging authorization: remove advisory locks from read-path vyom_can_message_user_v1 (P1-08)
-- Keep explicit pair locking on write-path RPCs.
CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(
  p_other_user_id uuid
)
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
BEGIN
  IF v_user_id IS NULL OR p_other_user_id IS NULL
     OR p_other_user_id = v_user_id
     OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
    RETURN false;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_user_id
  ) OR NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = p_other_user_id
  ) THEN
    RETURN false;
  END IF;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_user_private
  FROM public.profiles p
  WHERE p.id = v_user_id;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_other_private
  FROM public.profiles p
  WHERE p.id = p_other_user_id;

  IF NOT v_user_private AND NOT v_other_private THEN
    RETURN true;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_user_id
          AND fr.recipient_id = p_other_user_id)
        OR
        (fr.requester_id = p_other_user_id
          AND fr.recipient_id = v_user_id)
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_get_or_create_conversation(
  partner_id uuid
)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  my_id uuid := auth.uid();
  conversation_id text;
  first_participant uuid;
  second_participant uuid;
BEGIN
  IF my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF partner_id IS NULL OR partner_id = my_id THEN
    RAISE EXCEPTION 'A different chat participant is required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(my_id, partner_id);

  IF NOT public.vyom_can_message_user_v1(partner_id) THEN
    RAISE EXCEPTION 'This user is not authorized for a conversation'
      USING ERRCODE = '42501';
  END IF;

  first_participant := LEAST(my_id, partner_id);
  second_participant := GREATEST(my_id, partner_id);

  SELECT c.id
  INTO conversation_id
  FROM public.conversations c
  WHERE c.participant_a = first_participant
    AND c.participant_b = second_participant
  ORDER BY c.created_at ASC
  LIMIT 1;

  IF conversation_id IS NULL THEN
    INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (
      pg_catalog.gen_random_uuid()::text,
      first_participant,
      second_participant
    )
    RETURNING id INTO conversation_id;
  END IF;

  RETURN conversation_id;
END;
$$;

-- 4. Nearby RPCs & discoverable_profiles_v2: enforce auth, blocks, privacy, and age checks (P1-07, P2-01)
CREATE OR REPLACE FUNCTION public.nearby_profiles_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(profile jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
      AND public.is_current_member_active()
  ),
  candidates AS (
    SELECT
      to_jsonb(p) AS profile_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.profiles AS p
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE l.user_id <> (SELECT auth.uid())
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(p)->>'profile_type', 'real_user') = 'real_user'
      AND coalesce((to_jsonb(p)->>'age')::integer, 0) >= 18
      AND NOT EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = l.user_id
          AND (lower(pv.discoverability::text) IN ('false', 'hidden', 'off', 'private') OR pv.profile_visibility = 'private')
      )
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls c
        WHERE c.control = 'block'
          AND (
            (c.user_id = (SELECT auth.uid()) AND c.target_user_id = l.user_id)
            OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = l.user_id)
          )
      )
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', profile_row->'id',
      'first_name', profile_row->'first_name',
      'full_name', profile_row->'full_name',
      'barg_full_name', profile_row->'barg_full_name',
      'age', profile_row->'age',
      'profession', profile_row->'profession',
      'archetype', profile_row->'archetype',
      'city', profile_row->'city',
      'location', profile_row->'location',
      'bio', profile_row->'bio',
      'avatar_url', profile_row->'avatar_url',
      'avatar_urls', profile_row->'avatar_urls',
      'tags', profile_row->'tags',
      'compatibility_score', profile_row->'compatibility_score',
      'is_verified', profile_row->'is_verified',
      'is_official', profile_row->'is_official',
      'is_premium', profile_row->'is_premium',
      'zodiac', profile_row->'zodiac'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$function$;

CREATE OR REPLACE FUNCTION public.nearby_community_posts_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(post jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
  ),
  candidates AS (
    SELECT
      to_jsonb(c) AS post_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.community_posts AS c
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(c)->>'user_id'
    JOIN public.profiles AS p
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE coalesce((to_jsonb(c)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(c)->>'visibility', 'public') = 'public'
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls ctrl
        WHERE ctrl.control = 'block'
          AND (
            (ctrl.user_id = (SELECT auth.uid()) AND ctrl.target_user_id = l.user_id)
            OR (ctrl.target_user_id = (SELECT auth.uid()) AND ctrl.user_id = l.user_id)
          )
      )
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', post_row->'id',
      'user_id', post_row->'user_id',
      'author_name', post_row->'author_name',
      'author_avatar', post_row->'author_avatar',
      'circle_name', post_row->'circle_name',
      'title', post_row->'title',
      'content', post_row->'content',
      'media_url', post_row->'media_url',
      'tags', post_row->'tags',
      'likes_count', post_row->'likes_count',
      'comments_count', post_row->'comments_count',
      'created_at', post_row->'created_at'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE FUNCTION public.nearby_vyom_reels_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(reel jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
  ),
  candidates AS (
    SELECT
      to_jsonb(r) AS reel_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.vyom_reels AS r
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(r)->>'user_id'
    JOIN public.profiles AS p
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE coalesce((to_jsonb(r)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(r)->>'visibility', 'public') = 'public'
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls ctrl
        WHERE ctrl.control = 'block'
          AND (
            (ctrl.user_id = (SELECT auth.uid()) AND ctrl.target_user_id = l.user_id)
            OR (ctrl.target_user_id = (SELECT auth.uid()) AND ctrl.user_id = l.user_id)
          )
      )
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', reel_row->'id',
      'user_id', reel_row->'user_id',
      'video_url', reel_row->'video_url',
      'thumbnail_url', reel_row->'thumbnail_url',
      'prompt', reel_row->'prompt',
      'audio_track', reel_row->'audio_track',
      'caption', reel_row->'caption',
      'created_at', reel_row->'created_at',
      'author_name', reel_row->'author_name'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE VIEW public.discoverable_profiles_v2 AS
SELECT
  id,
  CASE
    WHEN (profile_field_sources ->> 'first_name') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN first_name
    ELSE NULL::text
  END AS first_name,
  CASE
    WHEN (profile_field_sources ->> 'age') = 'USER PROVIDED' THEN age
    ELSE NULL::integer
  END AS age,
  CASE
    WHEN (profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN gender
    ELSE NULL::text
  END AS gender,
  CASE
    WHEN (profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN bio
    ELSE NULL::text
  END AS bio,
  CASE
    WHEN (profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN profession
    ELSE NULL::text
  END AS profession,
  CASE
    WHEN (profile_field_sources ->> 'company') = 'USER PROVIDED' THEN company
    ELSE NULL::text
  END AS company,
  CASE
    WHEN (profile_field_sources ->> 'city') = 'USER PROVIDED' THEN city
    ELSE NULL::text
  END AS city,
  CASE
    WHEN (profile_field_sources ->> 'avatar_urls') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN avatar_urls
    ELSE '{}'::text[]
  END AS avatar_urls,
  CASE
    WHEN (profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN archetype
    ELSE NULL::text
  END AS archetype,
  CASE
    WHEN (profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN attachment_style
    ELSE NULL::text
  END AS attachment_style,
  CASE
    WHEN (profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN love_languages
    ELSE '{}'::jsonb
  END AS love_languages,
  is_verified,
  created_at,
  '{}'::jsonb AS profile_field_sources,
  profile_type,
  is_official,
  is_premium
FROM public.profiles p
WHERE is_current_member_active()
  AND profile_type = 'real_user'
  AND age >= 18
  AND age <= 120
  AND (profile_field_sources ->> 'age') = 'USER PROVIDED'
  AND is_suspended IS FALSE
  AND is_incognito IS FALSE
  AND is_active_discoverable_auth_profile(id)
  AND NOT EXISTS (
    SELECT 1
    FROM public.explore_user_controls c
    WHERE c.control = 'block'
      AND (
        (c.user_id = (SELECT auth.uid()) AND c.target_user_id = p.id)
        OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = p.id)
      )
  );

-- 5. Deterministic pagination index for Discover feed
CREATE INDEX IF NOT EXISTS profiles_created_at_id_desc_idx
  ON public.profiles (created_at DESC, id DESC);

NOTIFY pgrst, 'reload schema';

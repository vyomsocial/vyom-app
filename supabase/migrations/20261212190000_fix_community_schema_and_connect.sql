-- Fix live schema mismatches for Community Circles (create & join) and Search Connect (legacy/BARG profiles).
-- Safe, idempotent migration.

-- 1. Ensure public.communities has privacy and member_count columns matching create_community_v2 / apply_to_community_v1.
ALTER TABLE public.communities
  ADD COLUMN IF NOT EXISTS privacy text NOT NULL DEFAULT 'public',
  ADD COLUMN IF NOT EXISTS member_count integer NOT NULL DEFAULT 1;

-- Backfill member_count from active community_members rows.
UPDATE public.communities c
SET member_count = GREATEST(
  1,
  COALESCE(
    (
      SELECT count(*)::integer
      FROM public.community_members cm
      WHERE cm.community_id = c.id
        AND cm.status = 'active'
    ),
    0
  )
);

-- Keep privacy aligned with requires_approval where appropriate.
UPDATE public.communities
SET privacy = CASE WHEN COALESCE(requires_approval, false) THEN 'private' ELSE 'public' END
WHERE privacy IS NULL OR btrim(privacy) = '';

-- 2. Fix create_community_v2 so it populates both owner_id and created_by safely.
CREATE OR REPLACE FUNCTION public.create_community_v2(
  p_name text,
  p_handle text,
  p_description text,
  p_category text,
  p_privacy text DEFAULT 'public',
  p_rules text DEFAULT '',
  p_geo_scope text DEFAULT 'worldwide',
  p_radius_km integer DEFAULT 50,
  p_country text DEFAULT '',
  p_latitude double precision DEFAULT NULL,
  p_longitude double precision DEFAULT NULL,
  p_requires_approval boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_community_id uuid;
  v_scope text := COALESCE(NULLIF(btrim(p_geo_scope), ''), 'worldwide');
  v_radius integer := LEAST(500, GREATEST(1, COALESCE(p_radius_km, 50)));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '42501';
  END IF;
  IF v_scope NOT IN ('nearby', 'country', 'worldwide') THEN
    v_scope := 'worldwide';
  END IF;

  INSERT INTO public.communities (
    owner_id,
    created_by,
    name,
    handle,
    description,
    category,
    privacy,
    rules,
    geo_scope,
    radius_km,
    country,
    latitude,
    longitude,
    requires_approval,
    member_count
  )
  VALUES (
    v_user_id,
    v_user_id,
    btrim(p_name),
    lower(btrim(p_handle)),
    btrim(p_description),
    btrim(p_category),
    COALESCE(NULLIF(btrim(p_privacy), ''), CASE WHEN COALESCE(p_requires_approval, false) THEN 'private' ELSE 'public' END),
    COALESCE(btrim(p_rules), ''),
    v_scope,
    v_radius,
    COALESCE(btrim(p_country), ''),
    p_latitude,
    p_longitude,
    COALESCE(p_requires_approval, false),
    1
  )
  RETURNING id INTO v_community_id;

  INSERT INTO public.community_members (community_id, user_id, role, status)
  VALUES (v_community_id, v_user_id, 'owner', 'active')
  ON CONFLICT (community_id, user_id)
  DO UPDATE SET role = 'owner', status = 'active', updated_at = pg_catalog.now();

  RETURN jsonb_build_object('community_id', v_community_id);
END;
$$;

REVOKE ALL ON FUNCTION public.create_community_v2(text, text, text, text, text, text, text, integer, text, double precision, double precision, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_community_v2(text, text, text, text, text, text, text, integer, text, double precision, double precision, boolean) TO authenticated;

-- 3. Update apply_to_community_v1 to remain safe and update member_count cleanly.
CREATE OR REPLACE FUNCTION public.apply_to_community_v1(
  p_community_id uuid,
  p_message text DEFAULT '',
  p_user_lat double precision DEFAULT NULL,
  p_user_lon double precision DEFAULT NULL,
  p_user_country text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_comm record;
  v_req_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_comm
  FROM public.communities c
  WHERE c.id = p_community_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Circle not found'
      USING ERRCODE = 'P0002';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = v_user_id
      AND cm.status = 'active'
  ) THEN
    RETURN jsonb_build_object('status', 'active');
  END IF;

  IF NOT COALESCE(v_comm.requires_approval, false) THEN
    INSERT INTO public.community_members (community_id, user_id, role, status)
    VALUES (p_community_id, v_user_id, 'member', 'active')
    ON CONFLICT (community_id, user_id)
    DO UPDATE SET status = 'active', updated_at = pg_catalog.now();

    UPDATE public.communities
    SET member_count = (
      SELECT count(*)::integer FROM public.community_members
      WHERE community_id = p_community_id AND status = 'active'
    )
    WHERE id = p_community_id;

    RETURN jsonb_build_object('status', 'active');
  END IF;

  INSERT INTO public.community_join_requests (
    community_id,
    user_id,
    request_type,
    status,
    message
  )
  VALUES (
    p_community_id,
    v_user_id,
    'application',
    'pending',
    COALESCE(btrim(p_message), '')
  )
  ON CONFLICT (community_id, user_id, request_type)
  DO UPDATE SET
    status = 'pending',
    message = COALESCE(btrim(p_message), ''),
    updated_at = pg_catalog.now()
  RETURNING id INTO v_req_id;

  RETURN jsonb_build_object('request_id', v_req_id, 'status', 'pending');
END;
$$;

REVOKE ALL ON FUNCTION public.apply_to_community_v1(uuid, text, double precision, double precision, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.apply_to_community_v1(uuid, text, double precision, double precision, text) TO authenticated;

-- 4. Update send_friend_request so legacy/BARG profiles without an auth.users row
--    can still be followed/connected without throwing FK violation 23503.
CREATE OR REPLACE FUNCTION public.send_friend_request(
  p_recipient_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_request_id uuid;
  v_reverse_id uuid;
  v_conv_id text;
  v_is_private boolean := false;
  v_recipient_has_auth boolean := false;
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_recipient_id IS NULL OR p_recipient_id = v_my_id THEN
    RAISE EXCEPTION 'A different recipient is required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(v_my_id, p_recipient_id);

  IF public.vyom_pair_is_blocked_v1(p_recipient_id) THEN
    RAISE EXCEPTION 'This connection request is not allowed'
      USING ERRCODE = '42501';
  END IF;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_is_private
  FROM public.profiles p
  WHERE p.id = p_recipient_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Recipient profile does not exist'
      USING ERRCODE = 'P0002';
  END IF;

  SELECT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p_recipient_id)
  INTO v_recipient_has_auth;

  -- Legacy/synced BARG profiles without an auth.users row cannot be stored in
  -- friend_requests (FK to auth.users). Follow them cleanly in user_follows instead.
  IF NOT v_recipient_has_auth THEN
    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (v_my_id, p_recipient_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', NULL,
      'status', 'accepted',
      'is_private', v_is_private,
      'conversation_id', NULL,
      'follow_only', true
    );
  END IF;

  IF NOT v_is_private THEN
    INSERT INTO public.friend_requests (requester_id, recipient_id, status)
    VALUES (v_my_id, p_recipient_id, 'accepted')
    ON CONFLICT (requester_id, recipient_id)
    DO UPDATE SET
      status = 'accepted',
      updated_at = pg_catalog.now()
    RETURNING id INTO v_request_id;

    v_conv_id := public.vyom_get_or_create_conversation(p_recipient_id);

    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES
      (v_my_id, p_recipient_id::text),
      (p_recipient_id, v_my_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', v_request_id,
      'status', 'accepted',
      'is_private', false,
      'conversation_id', v_conv_id
    );
  END IF;

  SELECT fr.id
  INTO v_reverse_id
  FROM public.friend_requests fr
  WHERE fr.requester_id = p_recipient_id
    AND fr.recipient_id = v_my_id
    AND fr.status = 'pending'
  LIMIT 1;

  IF v_reverse_id IS NOT NULL THEN
    UPDATE public.friend_requests
    SET status = 'accepted',
        updated_at = pg_catalog.now()
    WHERE id = v_reverse_id
      AND recipient_id = v_my_id
      AND status = 'pending';

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Pending connect request is no longer available'
        USING ERRCODE = '40001';
    END IF;

    v_conv_id := public.vyom_get_or_create_conversation(p_recipient_id);
    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES
      (v_my_id, p_recipient_id::text),
      (p_recipient_id, v_my_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', v_reverse_id,
      'status', 'accepted',
      'is_private', true,
      'conversation_id', v_conv_id
    );
  END IF;

  INSERT INTO public.friend_requests (requester_id, recipient_id, status)
  VALUES (v_my_id, p_recipient_id, 'pending')
  ON CONFLICT (requester_id, recipient_id)
  DO UPDATE SET
    status = CASE
      WHEN public.friend_requests.status = 'accepted' THEN 'accepted'
      ELSE 'pending'
    END,
    updated_at = pg_catalog.now()
  RETURNING id INTO v_request_id;

  RETURN jsonb_build_object(
    'request_id', v_request_id,
    'status', 'pending',
    'is_private', true,
    'conversation_id', NULL
  );
END;
$$;

REVOKE ALL ON FUNCTION public.send_friend_request(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';

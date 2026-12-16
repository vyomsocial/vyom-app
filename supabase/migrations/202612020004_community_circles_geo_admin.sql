-- VYOM Community Circles: Geo-Scope (Nearby Radius / Country / Worldwide),
-- Invitations, Join Applications, and Full Admin Controls

ALTER TABLE public.communities
  ADD COLUMN IF NOT EXISTS geo_scope text NOT NULL DEFAULT 'worldwide'
    CHECK (geo_scope IN ('nearby', 'country', 'worldwide')),
  ADD COLUMN IF NOT EXISTS radius_km integer NOT NULL DEFAULT 50
    CHECK (radius_km BETWEEN 1 AND 500),
  ADD COLUMN IF NOT EXISTS country text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS latitude double precision,
  ADD COLUMN IF NOT EXISTS longitude double precision,
  ADD COLUMN IF NOT EXISTS requires_approval boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS created_by uuid REFERENCES auth.users(id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS public.community_join_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  request_type text NOT NULL CHECK (request_type IN ('application', 'invitation')),
  invited_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'accepted', 'rejected')),
  message text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS community_join_requests_unique_idx
  ON public.community_join_requests (community_id, user_id, request_type);

CREATE INDEX IF NOT EXISTS community_join_requests_user_status_idx
  ON public.community_join_requests (user_id, status);

ALTER TABLE public.community_join_requests ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.community_join_requests FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.community_join_requests TO authenticated;

DROP POLICY IF EXISTS community_join_requests_select ON public.community_join_requests;
CREATE POLICY community_join_requests_select
  ON public.community_join_requests
  FOR SELECT
  TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
  );

DROP POLICY IF EXISTS community_join_requests_insert ON public.community_join_requests;
CREATE POLICY community_join_requests_insert
  ON public.community_join_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (request_type = 'application' AND user_id = (SELECT auth.uid()))
    OR (
      request_type = 'invitation'
      AND invited_by = (SELECT auth.uid())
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

DROP POLICY IF EXISTS community_join_requests_update ON public.community_join_requests;
CREATE POLICY community_join_requests_update
  ON public.community_join_requests
  FOR UPDATE
  TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
  );

CREATE OR REPLACE FUNCTION public.vyom_haversine_km(
  lat1 double precision,
  lon1 double precision,
  lat2 double precision,
  lon2 double precision
)
RETURNS double precision
LANGUAGE sql
IMMUTABLE
AS $$
  SELECT CASE
    WHEN lat1 IS NULL OR lon1 IS NULL OR lat2 IS NULL OR lon2 IS NULL THEN NULL
    ELSE 6371.0 * 2.0 * asin(
      sqrt(
        least(
          1.0,
          power(sin(radians((lat2 - lat1) / 2.0)), 2)
          + cos(radians(lat1)) * cos(radians(lat2))
          * power(sin(radians((lon2 - lon1) / 2.0)), 2)
        )
      )
    )
  END;
$$;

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
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF v_scope NOT IN ('nearby', 'country', 'worldwide') THEN
    v_scope := 'worldwide';
  END IF;

  INSERT INTO public.communities (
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
    created_by,
    member_count
  )
  VALUES (
    btrim(p_name),
    lower(btrim(p_handle)),
    btrim(p_description),
    btrim(p_category),
    COALESCE(NULLIF(btrim(p_privacy), ''), 'public'),
    COALESCE(btrim(p_rules), ''),
    v_scope,
    v_radius,
    COALESCE(btrim(p_country), ''),
    p_latitude,
    p_longitude,
    COALESCE(p_requires_approval, false),
    v_user_id,
    1
  )
  RETURNING id INTO v_community_id;

  INSERT INTO public.community_members (community_id, user_id, role, status)
  VALUES (v_community_id, v_user_id, 'admin', 'active')
  ON CONFLICT (community_id, user_id)
  DO UPDATE SET role = 'admin', status = 'active';

  RETURN jsonb_build_object('community_id', v_community_id);
END;
$$;

REVOKE ALL ON FUNCTION public.create_community_v2(text, text, text, text, text, text, text, integer, text, double precision, double precision, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_community_v2(text, text, text, text, text, text, text, integer, text, double precision, double precision, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.update_community_settings_v1(
  p_community_id uuid,
  p_geo_scope text,
  p_radius_km integer,
  p_country text,
  p_latitude double precision,
  p_longitude double precision,
  p_requires_approval boolean,
  p_description text DEFAULT NULL,
  p_rules text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_scope text := COALESCE(NULLIF(btrim(p_geo_scope), ''), 'worldwide');
  v_radius integer := LEAST(500, GREATEST(1, COALESCE(p_radius_km, 50)));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = v_user_id
      AND cm.status = 'active'
      AND cm.role IN ('admin', 'owner')
  ) THEN
    RAISE EXCEPTION 'Only circle admins can update settings';
  END IF;

  IF v_scope NOT IN ('nearby', 'country', 'worldwide') THEN
    v_scope := 'worldwide';
  END IF;

  UPDATE public.communities
  SET geo_scope = v_scope,
      radius_km = v_radius,
      country = COALESCE(btrim(p_country), country),
      latitude = COALESCE(p_latitude, latitude),
      longitude = COALESCE(p_longitude, longitude),
      requires_approval = COALESCE(p_requires_approval, requires_approval),
      description = COALESCE(NULLIF(btrim(p_description), ''), description),
      rules = COALESCE(btrim(p_rules), rules)
  WHERE id = p_community_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.update_community_settings_v1(uuid, text, integer, text, double precision, double precision, boolean, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.update_community_settings_v1(uuid, text, integer, text, double precision, double precision, boolean, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.invite_user_to_community_v1(
  p_community_id uuid,
  p_target_user_id uuid,
  p_message text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_req_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = v_user_id
      AND cm.status = 'active'
      AND cm.role IN ('admin', 'owner', 'moderator')
  ) THEN
    RAISE EXCEPTION 'Only circle admins can invite members';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = p_target_user_id
      AND cm.status = 'active'
  ) THEN
    RETURN jsonb_build_object('status', 'already_member');
  END IF;

  INSERT INTO public.community_join_requests (
    community_id,
    user_id,
    request_type,
    invited_by,
    status,
    message
  )
  VALUES (
    p_community_id,
    p_target_user_id,
    'invitation',
    v_user_id,
    'pending',
    COALESCE(btrim(p_message), '')
  )
  ON CONFLICT (community_id, user_id, request_type)
  DO UPDATE SET
    status = 'pending',
    invited_by = v_user_id,
    message = COALESCE(btrim(p_message), ''),
    updated_at = pg_catalog.now()
  RETURNING id INTO v_req_id;

  RETURN jsonb_build_object('request_id', v_req_id, 'status', 'pending');
END;
$$;

REVOKE ALL ON FUNCTION public.invite_user_to_community_v1(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.invite_user_to_community_v1(uuid, uuid, text) TO authenticated;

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
  v_dist_km double precision;
  v_req_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_comm
  FROM public.communities c
  WHERE c.id = p_community_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Circle not found';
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

  -- Check geographic eligibility
  IF v_comm.geo_scope = 'nearby' AND v_comm.latitude IS NOT NULL AND v_comm.longitude IS NOT NULL THEN
    v_dist_km := public.vyom_haversine_km(v_comm.latitude, v_comm.longitude, p_user_lat, p_user_lon);
    IF v_dist_km IS NULL OR v_dist_km > v_comm.radius_km THEN
      RAISE EXCEPTION 'This circle is limited to members within % km.', v_comm.radius_km;
    END IF;
  ELSIF v_comm.geo_scope = 'country' AND nullif(btrim(v_comm.country), '') IS NOT NULL THEN
    IF lower(btrim(COALESCE(p_user_country, ''))) <> lower(btrim(v_comm.country)) THEN
      RAISE EXCEPTION 'This circle is limited to members in %.', v_comm.country;
    END IF;
  END IF;

  IF NOT COALESCE(v_comm.requires_approval, false) THEN
    INSERT INTO public.community_members (community_id, user_id, role, status)
    VALUES (p_community_id, v_user_id, 'member', 'active')
    ON CONFLICT (community_id, user_id)
    DO UPDATE SET status = 'active';

    UPDATE public.communities
    SET member_count = (
      SELECT count(*) FROM public.community_members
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

CREATE OR REPLACE FUNCTION public.respond_community_request_v1(
  p_request_id uuid,
  p_accept boolean
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_req record;
  v_is_admin boolean := false;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  SELECT * INTO v_req
  FROM public.community_join_requests r
  WHERE r.id = p_request_id
    AND r.status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pending request not found';
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = v_req.community_id
      AND cm.user_id = v_user_id
      AND cm.status = 'active'
      AND cm.role IN ('admin', 'owner', 'moderator')
  ) INTO v_is_admin;

  IF v_req.request_type = 'invitation' AND v_req.user_id <> v_user_id THEN
    RAISE EXCEPTION 'Only the invited user can respond to this invitation';
  END IF;
  IF v_req.request_type = 'application' AND NOT v_is_admin THEN
    RAISE EXCEPTION 'Only circle admins can approve or decline applications';
  END IF;

  UPDATE public.community_join_requests
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,
      updated_at = pg_catalog.now()
  WHERE id = p_request_id;

  IF p_accept THEN
    INSERT INTO public.community_members (community_id, user_id, role, status)
    VALUES (v_req.community_id, v_req.user_id, 'member', 'active')
    ON CONFLICT (community_id, user_id)
    DO UPDATE SET status = 'active';

    UPDATE public.communities
    SET member_count = (
      SELECT count(*) FROM public.community_members
      WHERE community_id = v_req.community_id AND status = 'active'
    )
    WHERE id = v_req.community_id;
  END IF;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.respond_community_request_v1(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_community_request_v1(uuid, boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_manage_community_member_v1(
  p_community_id uuid,
  p_target_user_id uuid,
  p_action text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.user_id = v_user_id
      AND cm.status = 'active'
      AND cm.role IN ('admin', 'owner')
  ) THEN
    RAISE EXCEPTION 'Only circle admins can manage members';
  END IF;
  IF p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'Cannot modify your own admin status here';
  END IF;

  IF p_action = 'remove' THEN
    DELETE FROM public.community_members
    WHERE community_id = p_community_id
      AND user_id = p_target_user_id;
  ELSIF p_action = 'promote_admin' THEN
    UPDATE public.community_members
    SET role = 'admin'
    WHERE community_id = p_community_id
      AND user_id = p_target_user_id
      AND status = 'active';
  ELSIF p_action = 'demote_member' THEN
    UPDATE public.community_members
    SET role = 'member'
    WHERE community_id = p_community_id
      AND user_id = p_target_user_id
      AND status = 'active';
  ELSE
    RAISE EXCEPTION 'Unsupported member action';
  END IF;

  UPDATE public.communities
  SET member_count = (
    SELECT count(*) FROM public.community_members
    WHERE community_id = p_community_id AND status = 'active'
  )
  WHERE id = p_community_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_manage_community_member_v1(uuid, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_manage_community_member_v1(uuid, uuid, text) TO authenticated;

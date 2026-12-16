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

COMMENT ON FUNCTION public.apply_to_community_v1(
  uuid, text, double precision, double precision, text
) IS
  'Geographic scope is discovery metadata, not membership authorization. Legacy location parameters are ignored; membership still follows approval and Circle privacy rules.';

REVOKE ALL ON FUNCTION public.apply_to_community_v1(
  uuid, text, double precision, double precision, text
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.apply_to_community_v1(
  uuid, text, double precision, double precision, text
) TO authenticated;

NOTIFY pgrst, 'reload schema';

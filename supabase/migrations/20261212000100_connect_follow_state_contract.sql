CREATE OR REPLACE FUNCTION public.get_profile_access_status_v1(
  p_target_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_is_private boolean := false;
  v_visibility_private boolean;
  v_request_status text := 'none';
  v_requester_id uuid;
  v_request_direction text := 'none';
  v_is_connected boolean := false;
BEGIN
  IF v_my_id IS NULL THEN
    RETURN jsonb_build_object(
      'is_private', true,
      'is_connected', false,
      'request_status', 'none',
      'request_direction', 'none'
    );
  END IF;
  IF p_target_id IS NULL THEN
    RAISE EXCEPTION 'A target profile is required'
      USING ERRCODE = '22023';
  END IF;

  SELECT COALESCE(p.is_private, false)
  INTO v_is_private
  FROM public.profiles p
  WHERE p.id = p_target_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target profile does not exist'
      USING ERRCODE = 'P0002';
  END IF;

  IF NOT v_is_private THEN
    SELECT pv.profile_visibility = 'private'
    INTO v_visibility_private
    FROM public.profile_visibility pv
    WHERE pv.user_id = p_target_id;
    IF FOUND THEN
      v_is_private := COALESCE(v_visibility_private, false);
    END IF;
  END IF;

  IF p_target_id = v_my_id THEN
    RETURN jsonb_build_object(
      'is_private', v_is_private,
      'is_connected', true,
      'request_status', 'accepted',
      'request_direction', 'accepted'
    );
  END IF;

  SELECT fr.status, fr.requester_id
  INTO v_request_status, v_requester_id
  FROM public.friend_requests fr
  WHERE (fr.requester_id = v_my_id AND fr.recipient_id = p_target_id)
     OR (fr.requester_id = p_target_id AND fr.recipient_id = v_my_id)
  ORDER BY
    CASE fr.status
      WHEN 'accepted' THEN 1
      WHEN 'pending' THEN 2
      WHEN 'rejected' THEN 3
      ELSE 4
    END,
    fr.updated_at DESC
  LIMIT 1;

  v_request_status := COALESCE(v_request_status, 'none');
  v_is_connected := (v_request_status = 'accepted');
  IF v_is_connected THEN
    v_request_direction := 'accepted';
  ELSIF v_requester_id IS NOT NULL THEN
    v_request_direction := CASE
      WHEN v_requester_id = v_my_id THEN 'outgoing'
      ELSE 'incoming'
    END;
  END IF;

  RETURN jsonb_build_object(
    'is_private', v_is_private,
    'is_connected', v_is_connected,
    'request_status', v_request_status,
    'request_direction', v_request_direction
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_profile_access_status_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_access_status_v1(uuid)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

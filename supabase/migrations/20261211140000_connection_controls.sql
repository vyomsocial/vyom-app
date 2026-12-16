CREATE OR REPLACE FUNCTION public.set_explore_user_control(
  p_target_user_id uuid,
  p_control text,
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
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'A different target user is required'
      USING ERRCODE = '22023';
  END IF;
  IF p_control IS NULL OR p_control NOT IN ('block', 'mute')
     OR p_enabled IS NULL THEN
    RAISE EXCEPTION 'A valid control and enabled state are required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(v_user_id, p_target_user_id);

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = p_target_user_id
  ) THEN
    RAISE EXCEPTION 'Target profile does not exist'
      USING ERRCODE = 'P0002';
  END IF;

  IF p_enabled THEN
    INSERT INTO public.explore_user_controls (
      user_id, target_user_id, control
    )
    VALUES (v_user_id, p_target_user_id, p_control)
    ON CONFLICT (user_id, target_user_id, control) DO NOTHING;
  ELSE
    DELETE FROM public.explore_user_controls
    WHERE user_id = v_user_id
      AND target_user_id = p_target_user_id
      AND control = p_control;
  END IF;

  IF p_control = 'block' AND p_enabled THEN
    DELETE FROM public.friend_requests
    WHERE (requester_id = v_user_id AND recipient_id = p_target_user_id)
       OR (requester_id = p_target_user_id AND recipient_id = v_user_id);

    DELETE FROM public.user_follows
    WHERE (follower_id = v_user_id AND target_id = p_target_user_id::text)
       OR (follower_id = p_target_user_id AND target_id = v_user_id::text);

    UPDATE public.calls
    SET status = 'ended',
        ended_at = pg_catalog.now(),
        ended_by = v_user_id,
        duration_seconds = CASE
          WHEN accepted_at IS NULL THEN 0
          ELSE GREATEST(
            0,
            LEAST(
              10800,
              FLOOR(EXTRACT(EPOCH FROM (pg_catalog.now() - accepted_at)))::integer
            )
          )
        END
    WHERE status IN ('ringing', 'accepted')
      AND (
        (caller_id = v_user_id AND receiver_id = p_target_user_id)
        OR (caller_id = p_target_user_id AND receiver_id = v_user_id)
      );
  END IF;

  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.remove_connection_v1(
  p_target_user_id uuid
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
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'A different target user is required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(v_user_id, p_target_user_id);
  IF public.vyom_pair_is_blocked_v1(p_target_user_id) THEN
    RAISE EXCEPTION 'This connection cannot be modified while blocked'
      USING ERRCODE = '42501';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_user_id AND fr.recipient_id = p_target_user_id)
        OR (fr.requester_id = p_target_user_id AND fr.recipient_id = v_user_id)
      )
  ) THEN
    RETURN false;
  END IF;

  DELETE FROM public.friend_requests
  WHERE status = 'accepted'
    AND (
      (requester_id = v_user_id AND recipient_id = p_target_user_id)
      OR (requester_id = p_target_user_id AND recipient_id = v_user_id)
    );

  DELETE FROM public.user_follows
  WHERE (follower_id = v_user_id AND target_id = p_target_user_id::text)
     OR (follower_id = p_target_user_id AND target_id = v_user_id::text);

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.remove_connection_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.remove_connection_v1(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.fetch_blocked_profiles_v1()
RETURNS TABLE (
  id uuid,
  first_name text,
  full_name text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.id, p.first_name, p.full_name
  FROM public.explore_user_controls c
  JOIN public.profiles p ON p.id = c.target_user_id
  WHERE c.user_id = auth.uid()
    AND c.control = 'block'
  ORDER BY COALESCE(
    NULLIF(pg_catalog.btrim(p.first_name), ''),
    NULLIF(pg_catalog.btrim(p.full_name), ''),
    p.id::text
  );
$$;

REVOKE ALL ON FUNCTION public.fetch_blocked_profiles_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fetch_blocked_profiles_v1()
  TO authenticated;

NOTIFY pgrst, 'reload schema';

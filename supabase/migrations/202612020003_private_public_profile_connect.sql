-- VYOM Private vs Public Profile Visibility & Direct/Request Connect Flow
-- 1. Public profiles (is_private = false): Connect button directly connects,
--    creates conversation + mutual user_follows, and notifies recipient.
-- 2. Private profiles (is_private = true): Connect button sends a pending
--    request; recipient can Accept or Decline; full profile is gated until accepted.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_private boolean NOT NULL DEFAULT false;

-- Backfill from profile_visibility if rows already exist
UPDATE public.profiles p
SET is_private = true
FROM public.profile_visibility pv
WHERE pv.user_id = p.id
  AND pv.profile_visibility = 'private'
  AND p.is_private = false;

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
  v_request_status text := 'none';
  v_is_connected boolean := false;
BEGIN
  IF v_my_id IS NULL THEN
    RETURN jsonb_build_object(
      'is_private', true,
      'is_connected', false,
      'request_status', 'none'
    );
  END IF;

  SELECT COALESCE(p.is_private, false)
  INTO v_is_private
  FROM public.profiles p
  WHERE p.id = p_target_id;

  IF NOT v_is_private THEN
    SELECT COALESCE(pv.profile_visibility = 'private', false)
    INTO v_is_private
    FROM public.profile_visibility pv
    WHERE pv.user_id = p_target_id;
  END IF;

  IF p_target_id = v_my_id THEN
    RETURN jsonb_build_object(
      'is_private', v_is_private,
      'is_connected', true,
      'request_status', 'accepted'
    );
  END IF;

  SELECT fr.status
  INTO v_request_status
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
  v_is_connected := (NOT v_is_private) OR (v_request_status = 'accepted');

  RETURN jsonb_build_object(
    'is_private', v_is_private,
    'is_connected', v_is_connected,
    'request_status', v_request_status
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_profile_access_status_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_access_status_v1(uuid) TO authenticated;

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
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  IF p_recipient_id IS NULL OR p_recipient_id = v_my_id THEN
    RAISE EXCEPTION 'A different recipient is required';
  END IF;

  SELECT COALESCE(p.is_private, false)
  INTO v_is_private
  FROM public.profiles p
  WHERE p.id = p_recipient_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Recipient profile does not exist';
  END IF;

  IF NOT v_is_private THEN
    SELECT COALESCE(pv.profile_visibility = 'private', false)
    INTO v_is_private
    FROM public.profile_visibility pv
    WHERE pv.user_id = p_recipient_id;
  END IF;

  -- Public profile: connect directly without waiting for approval.
  IF NOT COALESCE(v_is_private, false) THEN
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

  -- Private profile: if recipient already sent us a pending request, auto-accept.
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
    WHERE id = v_reverse_id;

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
    'is_private', true
  );
END;
$$;

REVOKE ALL ON FUNCTION public.send_friend_request(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid) TO authenticated;

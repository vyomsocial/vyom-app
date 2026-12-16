CREATE TABLE IF NOT EXISTS public.explore_user_controls (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  control text NOT NULL CHECK (control IN ('block', 'mute')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT explore_user_controls_not_self
    CHECK (user_id <> target_user_id),
  PRIMARY KEY (user_id, target_user_id, control)
);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'explore_user_controls'
      AND column_name = 'user_id'
      AND data_type = 'uuid'
  ) OR NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'explore_user_controls'
      AND column_name = 'target_user_id'
      AND data_type = 'uuid'
  ) OR NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'explore_user_controls'
      AND column_name = 'control'
      AND data_type = 'text'
  ) THEN
    RAISE EXCEPTION
      'public.explore_user_controls has an incompatible existing schema; reconcile it before applying this migration';
  END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS explore_user_controls_block_reverse_idx
  ON public.explore_user_controls (target_user_id, user_id)
  WHERE control = 'block';

ALTER TABLE public.explore_user_controls ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.explore_user_controls FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.explore_user_controls TO authenticated;

DO $$
DECLARE
  v_policy record;
BEGIN
  FOR v_policy IN
    SELECT policyname
    FROM pg_catalog.pg_policies
    WHERE schemaname = 'public'
      AND tablename = 'explore_user_controls'
  LOOP
    EXECUTE pg_catalog.format(
      'DROP POLICY %I ON public.explore_user_controls',
      v_policy.policyname
    );
  END LOOP;
END;
$$;

CREATE POLICY explore_user_controls_read_own
  ON public.explore_user_controls
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.vyom_lock_user_pair_v1(
  p_first_user_id uuid,
  p_second_user_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_first uuid;
  v_second uuid;
  v_pair_key text;
BEGIN
  IF p_first_user_id IS NULL OR p_second_user_id IS NULL
     OR p_first_user_id = p_second_user_id THEN
    RAISE EXCEPTION 'A pair of different users is required'
      USING ERRCODE = '22023';
  END IF;

  v_first := LEAST(p_first_user_id, p_second_user_id);
  v_second := GREATEST(p_first_user_id, p_second_user_id);
  v_pair_key := v_first::text || ':' || v_second::text;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_first::text)
  );
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_second::text)
  );
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_pair_key)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_lock_user_pair_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.vyom_lock_profile_privacy_change_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid;
BEGIN
  IF TG_TABLE_NAME = 'profiles' THEN
    v_user_id := NEW.id;
  ELSE
    v_user_id := NEW.user_id;
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(v_user_id::text)
  );
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_lock_profile_privacy_change_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_profiles_privacy_pair_lock
  ON public.profiles;
CREATE TRIGGER vyom_profiles_privacy_pair_lock
  BEFORE INSERT OR UPDATE OF is_private
  ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_lock_profile_privacy_change_v1();

DROP TRIGGER IF EXISTS vyom_profile_visibility_pair_lock
  ON public.profile_visibility;
CREATE TRIGGER vyom_profile_visibility_pair_lock
  BEFORE INSERT OR UPDATE OF profile_visibility
  ON public.profile_visibility
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_lock_profile_privacy_change_v1();

CREATE OR REPLACE FUNCTION public.vyom_pair_is_blocked_v1(
  p_other_user_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT auth.uid() IS NULL
    OR p_other_user_id IS NULL
    OR p_other_user_id = auth.uid()
    OR EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = auth.uid() AND c.target_user_id = p_other_user_id)
          OR (c.user_id = p_other_user_id AND c.target_user_id = auth.uid())
        )
    );
$$;

REVOKE ALL ON FUNCTION public.vyom_pair_is_blocked_v1(uuid)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(
  p_other_user_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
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

  PERFORM public.vyom_lock_user_pair_v1(v_user_id, p_other_user_id);

  IF public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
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

REVOKE ALL ON FUNCTION public.vyom_can_message_user_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_message_user_v1(uuid)
  TO authenticated;

CREATE INDEX IF NOT EXISTS friend_requests_accepted_reverse_pair_idx
  ON public.friend_requests (recipient_id, requester_id)
  WHERE status = 'accepted';

DROP FUNCTION IF EXISTS public.set_explore_user_control(uuid, text, boolean);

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

REVOKE ALL ON FUNCTION public.set_explore_user_control(uuid, text, boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_explore_user_control(uuid, text, boolean)
  TO authenticated;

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

REVOKE ALL ON FUNCTION public.vyom_get_or_create_conversation(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_get_or_create_conversation(uuid)
  TO authenticated;

DROP POLICY IF EXISTS conversations_create_participant
  ON public.conversations;
CREATE POLICY conversations_create_participant
  ON public.conversations
  FOR INSERT TO authenticated
  WITH CHECK (
    (
      participant_a = (SELECT auth.uid())
      AND participant_a < participant_b
      AND public.vyom_can_message_user_v1(participant_b)
    )
    OR
    (
      participant_b = (SELECT auth.uid())
      AND participant_a < participant_b
      AND public.vyom_can_message_user_v1(participant_a)
    )
  );

DROP POLICY IF EXISTS messages_send_as_conversation_participant
  ON public.messages;
CREATE POLICY messages_send_as_conversation_participant
  ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    sender_id = (SELECT auth.uid())
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (
          (
            c.participant_a = (SELECT auth.uid())
            AND public.vyom_can_message_user_v1(c.participant_b)
          )
          OR
          (
            c.participant_b = (SELECT auth.uid())
            AND public.vyom_can_message_user_v1(c.participant_a)
          )
        )
    )
  );

DROP POLICY IF EXISTS friend_requests_insert_requester
  ON public.friend_requests;
DROP POLICY IF EXISTS friend_requests_update_participant
  ON public.friend_requests;
DROP POLICY IF EXISTS friend_requests_delete_requester
  ON public.friend_requests;
REVOKE INSERT, UPDATE, DELETE ON TABLE public.friend_requests
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.friend_requests TO authenticated;

CREATE OR REPLACE FUNCTION public.get_profile_access_status_v1(
  p_target_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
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
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_is_private
  FROM public.profiles p
  WHERE p.id = p_target_id;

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
  v_is_connected :=
    public.vyom_can_message_user_v1(p_target_id)
    AND (NOT v_is_private OR v_request_status = 'accepted');

  RETURN jsonb_build_object(
    'is_private', v_is_private,
    'is_connected', v_is_connected,
    'request_status', v_request_status
  );
END;
$$;

REVOKE ALL ON FUNCTION public.get_profile_access_status_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profile_access_status_v1(uuid)
  TO authenticated;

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
    'is_private', true
  );
END;
$$;

REVOKE ALL ON FUNCTION public.send_friend_request(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.respond_friend_request(
  p_request_id uuid,
  p_accept boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_requester_id uuid;
  v_updated_requester_id uuid;
  v_conv_id text;
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_request_id IS NULL OR p_accept IS NULL THEN
    RAISE EXCEPTION 'A request ID and decision are required'
      USING ERRCODE = '22023';
  END IF;

  SELECT fr.requester_id
  INTO v_requester_id
  FROM public.friend_requests fr
  WHERE fr.id = p_request_id
    AND fr.recipient_id = v_my_id
    AND fr.status = 'pending';

  IF v_requester_id IS NULL THEN
    RAISE EXCEPTION 'Pending connect request not found'
      USING ERRCODE = '42501';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(v_my_id, v_requester_id);

  IF public.vyom_pair_is_blocked_v1(v_requester_id) THEN
    RAISE EXCEPTION 'This connection request is not allowed'
      USING ERRCODE = '42501';
  END IF;

  UPDATE public.friend_requests
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,
      updated_at = pg_catalog.now()
  WHERE id = p_request_id
    AND recipient_id = v_my_id
    AND requester_id = v_requester_id
    AND status = 'pending'
  RETURNING requester_id INTO v_updated_requester_id;

  IF v_updated_requester_id IS NULL THEN
    RAISE EXCEPTION 'Pending connect request is no longer available'
      USING ERRCODE = '40001';
  END IF;

  IF p_accept THEN
    v_conv_id := public.vyom_get_or_create_conversation(v_requester_id);
    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES
      (v_my_id, v_requester_id::text),
      (v_requester_id, v_my_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'accepted', true,
      'conversation_id', v_conv_id
    );
  END IF;

  RETURN jsonb_build_object('accepted', false);
END;
$$;

REVOKE ALL ON FUNCTION public.respond_friend_request(uuid, boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.vyom_start_call_v1(
  p_call_id uuid,
  p_conversation_id text,
  p_receiver_id uuid,
  p_call_type text
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_caller_id uuid := auth.uid();
BEGIN
  IF v_caller_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_call_id IS NULL OR p_receiver_id IS NULL
     OR p_receiver_id = v_caller_id
     OR p_call_type NOT IN ('voice', 'video') THEN
    RAISE EXCEPTION 'Invalid call request'
      USING ERRCODE = '22023';
  END IF;

  IF NOT public.vyom_can_message_user_v1(p_receiver_id) THEN
    RAISE EXCEPTION 'This user is not authorized for a call'
      USING ERRCODE = '42501';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND (
        (c.participant_a = v_caller_id AND c.participant_b = p_receiver_id)
        OR (c.participant_b = v_caller_id AND c.participant_a = p_receiver_id)
      )
  ) THEN
    RAISE EXCEPTION 'Call participants are not members of this conversation'
      USING ERRCODE = '42501';
  END IF;

  IF (
    SELECT count(*)
    FROM public.calls c
    WHERE c.caller_id = v_caller_id
      AND c.created_at >= pg_catalog.now() - interval '10 minutes'
  ) >= 10 OR (
    SELECT count(*)
    FROM public.calls c
    WHERE c.caller_id = v_caller_id
      AND c.receiver_id = p_receiver_id
      AND c.created_at >= pg_catalog.now() - interval '10 minutes'
  ) >= 3 THEN
    RAISE EXCEPTION 'Call rate limit reached. Try again later'
      USING ERRCODE = 'P0001';
  END IF;

  UPDATE public.calls
  SET status = 'missed', ended_at = pg_catalog.now(), ended_by = receiver_id
  WHERE status = 'ringing'
    AND created_at < pg_catalog.now() - interval '45 seconds'
    AND (caller_id IN (v_caller_id, p_receiver_id)
      OR receiver_id IN (v_caller_id, p_receiver_id));

  UPDATE public.calls
  SET status = 'ended',
      ended_at = accepted_at + interval '3 hours',
      ended_by = NULL,
      duration_seconds = 10800
  WHERE status = 'accepted'
    AND accepted_at <= pg_catalog.now() - interval '3 hours'
    AND (caller_id IN (v_caller_id, p_receiver_id)
      OR receiver_id IN (v_caller_id, p_receiver_id));

  IF EXISTS (
    SELECT 1
    FROM public.calls c
    WHERE c.status IN ('ringing', 'accepted')
      AND (c.caller_id IN (v_caller_id, p_receiver_id)
        OR c.receiver_id IN (v_caller_id, p_receiver_id))
  ) THEN
    RAISE EXCEPTION 'One of the participants is already on a call'
      USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.calls (
    id, conversation_id, caller_id, receiver_id, call_type
  )
  VALUES (p_call_id, p_conversation_id, v_caller_id, p_receiver_id, p_call_type);
  RETURN p_call_id;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_start_call_v1(uuid, text, uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_start_call_v1(uuid, text, uuid, text)
  TO authenticated;

CREATE POLICY calls_chat_authorization_read_guard_v1
  ON realtime.messages
  AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    extension <> 'broadcast'
    OR realtime.topic() NOT LIKE 'vyom_call:%'
    OR EXISTS (
      SELECT 1
      FROM public.calls c
      WHERE c.id::text = substring(realtime.topic() FROM 11)
        AND (
          (c.caller_id = auth.uid()
            AND public.vyom_can_message_user_v1(c.receiver_id))
          OR
          (c.receiver_id = auth.uid()
            AND public.vyom_can_message_user_v1(c.caller_id))
        )
    )
  );

CREATE POLICY calls_chat_authorization_send_guard_v1
  ON realtime.messages
  AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    extension <> 'broadcast'
    OR realtime.topic() NOT LIKE 'vyom_call:%'
    OR EXISTS (
      SELECT 1
      FROM public.calls c
      WHERE c.id::text = substring(realtime.topic() FROM 11)
        AND (
          (c.caller_id = auth.uid()
            AND public.vyom_can_message_user_v1(c.receiver_id))
          OR
          (c.receiver_id = auth.uid()
            AND public.vyom_can_message_user_v1(c.caller_id))
        )
    )
  );

NOTIFY pgrst, 'reload schema';

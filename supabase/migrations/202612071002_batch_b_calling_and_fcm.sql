-- Batch B: Calling Concurrency Lock & FCM Token Reassignment
-- Findings covered: P1-16, P1-17

-- 1. P1-16: Acquire canonical vyom_lock_user_pair_v1 before checking active calls
-- or inserting a new call row in vyom_start_call_v1.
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

  -- Serialize simultaneous call attempts between the same user pair.
  PERFORM public.vyom_lock_user_pair_v1(v_caller_id, p_receiver_id);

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

-- 2. P1-17: Allow reassigning a device FCM token to the newly authenticated
-- user on shared devices instead of failing on stale prior-account ownership.
CREATE OR REPLACE FUNCTION public.vyom_register_call_push_token_v1(p_token text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  IF p_token IS NULL OR length(p_token) NOT BETWEEN 1 AND 4096 THEN
    RAISE EXCEPTION 'Invalid notification token';
  END IF;

  INSERT INTO public.call_push_tokens (token, user_id, platform, updated_at)
  VALUES (p_token, v_user_id, 'android', pg_catalog.now())
  ON CONFLICT (token) DO UPDATE
    SET user_id = EXCLUDED.user_id,
        platform = EXCLUDED.platform,
        updated_at = pg_catalog.now();

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_register_call_push_token_v1(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_register_call_push_token_v1(text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

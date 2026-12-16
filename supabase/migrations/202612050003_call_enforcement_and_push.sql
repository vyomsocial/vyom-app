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
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  IF p_call_id IS NULL OR p_receiver_id IS NULL
     OR p_receiver_id = v_caller_id
     OR p_call_type NOT IN ('voice', 'video') THEN
    RAISE EXCEPTION 'Invalid call request';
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
    RAISE EXCEPTION 'Call participants are not members of this conversation';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(LEAST(v_caller_id::text, p_receiver_id::text))
  );
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(GREATEST(v_caller_id::text, p_receiver_id::text))
  );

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
    RAISE EXCEPTION 'Call rate limit reached. Try again later.';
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
    RAISE EXCEPTION 'One of the participants is already on a call';
  END IF;

  INSERT INTO public.calls (
    id, conversation_id, caller_id, receiver_id, call_type
  )
  VALUES (p_call_id, p_conversation_id, v_caller_id, p_receiver_id, p_call_type);
  RETURN p_call_id;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_update_call_status_v1(
  p_call_id uuid,
  p_status text,
  p_duration_seconds integer DEFAULT 0
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_call public.calls%ROWTYPE;
  v_user_id uuid := auth.uid();
  v_duration integer;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  SELECT * INTO v_call
  FROM public.calls
  WHERE id = p_call_id
  FOR UPDATE;
  IF NOT FOUND OR (v_call.caller_id <> v_user_id AND v_call.receiver_id <> v_user_id) THEN
    RAISE EXCEPTION 'Call not found or access denied';
  END IF;

  IF v_call.status = 'accepted'
      AND v_call.accepted_at <= pg_catalog.now() - interval '3 hours' THEN
    UPDATE public.calls
    SET status = 'ended',
        ended_at = v_call.accepted_at + interval '3 hours',
        ended_by = NULL,
        duration_seconds = 10800
    WHERE id = p_call_id;
    RETURN true;
  END IF;

  IF p_status = 'accepted'
      AND v_call.status = 'ringing'
      AND v_call.created_at < pg_catalog.now() - interval '45 seconds' THEN
    UPDATE public.calls
      SET status = 'missed', ended_at = pg_catalog.now(), ended_by = v_user_id
      WHERE id = p_call_id;
    RETURN false;
  END IF;

  IF p_status = 'accepted' AND v_call.receiver_id = v_user_id
      AND v_call.status = 'ringing' THEN
    UPDATE public.calls
      SET status = 'accepted', accepted_at = pg_catalog.now()
      WHERE id = p_call_id;
  ELSIF p_status IN ('rejected', 'busy')
      AND v_call.receiver_id = v_user_id AND v_call.status = 'ringing' THEN
    UPDATE public.calls
      SET status = p_status, ended_at = pg_catalog.now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'missed' AND v_call.status = 'ringing'
      AND (v_call.caller_id = v_user_id OR v_call.receiver_id = v_user_id) THEN
    UPDATE public.calls
      SET status = 'missed', ended_at = pg_catalog.now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'cancelled' AND v_call.caller_id = v_user_id
      AND v_call.status = 'ringing' THEN
    UPDATE public.calls
      SET status = 'cancelled', ended_at = pg_catalog.now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'ended' AND v_call.status = 'accepted' THEN
    v_duration := greatest(
      0,
      least(
        10800,
        floor(extract(epoch FROM (pg_catalog.now() - v_call.accepted_at)))::integer
      )
    );
    UPDATE public.calls
      SET status = 'ended',
          ended_at = pg_catalog.now(),
          ended_by = v_user_id,
          duration_seconds = v_duration
      WHERE id = p_call_id;
  ELSIF p_status = 'failed' AND v_call.status IN ('ringing', 'accepted') THEN
    v_duration := CASE
      WHEN v_call.accepted_at IS NULL THEN 0
      ELSE greatest(
        0,
        least(
          10800,
          floor(extract(epoch FROM (pg_catalog.now() - v_call.accepted_at)))::integer
        )
      )
    END;
    UPDATE public.calls
      SET status = 'failed',
          ended_at = pg_catalog.now(),
          ended_by = v_user_id,
          duration_seconds = v_duration
      WHERE id = p_call_id;
  ELSE
    RAISE EXCEPTION 'Invalid call status transition';
  END IF;
  RETURN true;
END;
$$;

CREATE TABLE public.call_push_tokens (
  token text PRIMARY KEY CHECK (length(token) BETWEEN 1 AND 4096),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  platform text NOT NULL CHECK (platform = 'android'),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.call_push_tokens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.call_push_tokens FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.call_push_tokens TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_register_call_push_token_v1(p_token text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_registered boolean;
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
        updated_at = pg_catalog.now()
    WHERE public.call_push_tokens.user_id = EXCLUDED.user_id
  RETURNING true INTO v_registered;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Notification token is already registered to another account';
  END IF;
  RETURN v_registered;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_unregister_call_push_token_v1(p_token text)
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
  DELETE FROM public.call_push_tokens
  WHERE token = p_token AND user_id = v_user_id;
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_register_call_push_token_v1(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_register_call_push_token_v1(text)
  TO authenticated;
REVOKE ALL ON FUNCTION public.vyom_unregister_call_push_token_v1(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_unregister_call_push_token_v1(text)
  TO authenticated;

CREATE TABLE public.call_push_notification_dispatches (
  call_id uuid PRIMARY KEY REFERENCES public.calls(id) ON DELETE CASCADE,
  lease_id uuid,
  lease_expires_at timestamptz NOT NULL DEFAULT '-infinity',
  attempts integer NOT NULL DEFAULT 0 CHECK (attempts BETWEEN 0 AND 3),
  sent_at timestamptz,
  last_error_code text,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.call_push_notification_dispatches ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.call_push_notification_dispatches FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE
  ON TABLE public.call_push_notification_dispatches TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_claim_call_push_notification_v1(
  p_call_id uuid,
  p_lease_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_claimed boolean;
BEGIN
  IF p_call_id IS NULL OR p_lease_id IS NULL
     OR NOT EXISTS (
       SELECT 1
       FROM public.calls c
       WHERE c.id = p_call_id
         AND c.status = 'ringing'
         AND c.created_at >= pg_catalog.now() - interval '45 seconds'
     ) THEN
    RETURN false;
  END IF;

  INSERT INTO public.call_push_notification_dispatches (
    call_id, lease_id, lease_expires_at, attempts, updated_at
  )
  VALUES (
    p_call_id, p_lease_id, pg_catalog.now() + interval '90 seconds', 1, pg_catalog.now()
  )
  ON CONFLICT (call_id) DO UPDATE
    SET lease_id = EXCLUDED.lease_id,
        lease_expires_at = EXCLUDED.lease_expires_at,
        attempts = public.call_push_notification_dispatches.attempts + 1,
        updated_at = pg_catalog.now()
    WHERE public.call_push_notification_dispatches.sent_at IS NULL
      AND public.call_push_notification_dispatches.attempts < 3
      AND (
        public.call_push_notification_dispatches.lease_id IS NULL
        OR public.call_push_notification_dispatches.lease_expires_at <= pg_catalog.now()
      )
  RETURNING true INTO v_claimed;

  RETURN COALESCE(v_claimed, false);
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_finish_call_push_notification_v1(
  p_call_id uuid,
  p_lease_id uuid,
  p_sent boolean,
  p_error_code text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.call_push_notification_dispatches
  SET lease_id = NULL,
      lease_expires_at = '-infinity',
      sent_at = CASE WHEN p_sent THEN pg_catalog.now() ELSE sent_at END,
      last_error_code = CASE
        WHEN p_sent THEN NULL
        WHEN p_error_code IN ('no_device_tokens', 'firebase_configuration',
          'oauth_token_failed', 'fcm_delivery_failed') THEN p_error_code
        ELSE 'unknown'
      END,
      updated_at = pg_catalog.now()
  WHERE call_id = p_call_id AND lease_id = p_lease_id;
  RETURN FOUND;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_claim_call_push_notification_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_claim_call_push_notification_v1(uuid, uuid)
  TO service_role;
REVOKE ALL ON FUNCTION public.vyom_finish_call_push_notification_v1(uuid, uuid, boolean, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_finish_call_push_notification_v1(uuid, uuid, boolean, text)
  TO service_role;

CREATE EXTENSION IF NOT EXISTS pg_cron;

CREATE OR REPLACE FUNCTION public.vyom_enforce_call_duration_v1()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_ended_count integer;
BEGIN
  UPDATE public.calls
  SET status = 'ended',
      ended_at = accepted_at + interval '3 hours',
      ended_by = NULL,
      duration_seconds = 10800
  WHERE status = 'accepted'
    AND accepted_at <= pg_catalog.now() - interval '3 hours';
  GET DIAGNOSTICS v_ended_count = ROW_COUNT;
  RETURN v_ended_count;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_enforce_call_duration_v1()
  FROM PUBLIC, anon, authenticated;

DO $$
DECLARE
  v_job_id bigint;
BEGIN
  SELECT jobid INTO v_job_id
  FROM cron.job
  WHERE jobname = 'vyom-enforce-call-duration';
  IF v_job_id IS NOT NULL THEN
    PERFORM cron.unschedule(v_job_id);
  END IF;
  PERFORM cron.schedule(
    'vyom-enforce-call-duration',
    '* * * * *',
    'SELECT public.vyom_enforce_call_duration_v1();'
  );
END;
$$;

DROP POLICY IF EXISTS calls_broadcast_read_guard ON realtime.messages;
CREATE POLICY calls_broadcast_read_guard
  ON realtime.messages
  AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    extension <> 'broadcast'
    OR realtime.topic() NOT LIKE 'vyom_call:%'
    OR (
      payload ->> 'version' = '1'
      AND payload ->> 'call_id' = substring(realtime.topic() FROM 11)
      AND payload ->> 'sender_user_id' <> auth.uid()::text
      AND payload ->> 'recipient_user_id' = auth.uid()::text
      AND EXISTS (
        SELECT 1 FROM public.calls c
        WHERE c.id::text = substring(realtime.topic() FROM 11)
          AND (
            (c.caller_id::text = payload ->> 'sender_user_id'
              AND c.receiver_id = auth.uid())
            OR (c.receiver_id::text = payload ->> 'sender_user_id'
              AND c.caller_id = auth.uid())
          )
          AND (
            (c.status = 'ringing'
              AND c.created_at >= pg_catalog.now() - interval '45 seconds')
            OR (c.status = 'accepted'
              AND c.accepted_at >= pg_catalog.now() - interval '3 hours')
          )
      )
    )
  );

DROP POLICY IF EXISTS calls_broadcast_send_guard ON realtime.messages;
CREATE POLICY calls_broadcast_send_guard
  ON realtime.messages
  AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    extension <> 'broadcast'
    OR realtime.topic() NOT LIKE 'vyom_call:%'
    OR (
      payload ->> 'version' = '1'
      AND payload ->> 'call_id' = substring(realtime.topic() FROM 11)
      AND payload ->> 'sender_user_id' = auth.uid()::text
      AND EXISTS (
        SELECT 1 FROM public.calls c
        WHERE c.id::text = substring(realtime.topic() FROM 11)
          AND (
            (
              payload ->> 'recipient_user_id' = c.receiver_id::text
              AND c.caller_id = auth.uid()
              AND payload ->> 'event_type' IN (
                'call_offer', 'call_cancelled', 'call_timeout',
                'ice_restart_offer'
              )
            )
            OR (
              payload ->> 'recipient_user_id' = c.caller_id::text
              AND c.receiver_id = auth.uid()
              AND payload ->> 'event_type' IN (
                'call_answer', 'call_accepted', 'call_rejected', 'call_busy',
                'ice_restart_answer', 'ice_restart_request'
              )
            )
            OR (
              payload ->> 'event_type' IN (
                'ice_candidate', 'call_ended', 'call_failed'
              )
              AND (
                (c.caller_id = auth.uid()
                  AND payload ->> 'recipient_user_id' = c.receiver_id::text)
                OR (c.receiver_id = auth.uid()
                  AND payload ->> 'recipient_user_id' = c.caller_id::text)
              )
            )
          )
          AND (
            (c.status = 'ringing'
              AND c.created_at >= pg_catalog.now() - interval '45 seconds')
            OR (c.status = 'accepted'
              AND c.accepted_at >= pg_catalog.now() - interval '3 hours')
          )
      )
    )
  );

CREATE POLICY calls_participant_ice_restart_send
  ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    extension = 'broadcast'
    AND realtime.topic() LIKE 'vyom_call:%'
    AND payload ->> 'version' = '1'
    AND payload ->> 'call_id' = substring(realtime.topic() FROM 11)
    AND payload ->> 'sender_user_id' = auth.uid()::text
    AND EXISTS (
      SELECT 1 FROM public.calls c
      WHERE c.id::text = substring(realtime.topic() FROM 11)
        AND (
          (
            c.caller_id = auth.uid()
            AND c.receiver_id::text = payload ->> 'recipient_user_id'
            AND payload ->> 'event_type' = 'ice_restart_offer'
          )
          OR (
            c.receiver_id = auth.uid()
            AND c.caller_id::text = payload ->> 'recipient_user_id'
            AND payload ->> 'event_type' IN (
              'ice_restart_answer', 'ice_restart_request'
            )
          )
        )
        AND (
          (c.status = 'ringing'
            AND c.created_at >= pg_catalog.now() - interval '45 seconds')
          OR (c.status = 'accepted'
            AND c.accepted_at >= pg_catalog.now() - interval '3 hours')
        )
    )
  );

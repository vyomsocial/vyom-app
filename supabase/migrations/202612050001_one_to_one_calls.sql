CREATE TABLE IF NOT EXISTS public.calls (
  id uuid PRIMARY KEY,
  conversation_id text NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  caller_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  receiver_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  call_type text NOT NULL CHECK (call_type IN ('voice', 'video')),
  status text NOT NULL DEFAULT 'ringing'
    CHECK (status IN ('ringing', 'accepted', 'rejected', 'busy', 'cancelled', 'missed', 'ended', 'failed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  accepted_at timestamptz,
  ended_at timestamptz,
  duration_seconds integer NOT NULL DEFAULT 0 CHECK (duration_seconds >= 0),
  ended_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  CONSTRAINT calls_distinct_participants CHECK (caller_id <> receiver_id)
);

CREATE INDEX IF NOT EXISTS calls_caller_created_idx
  ON public.calls (caller_id, created_at DESC);
CREATE INDEX IF NOT EXISTS calls_receiver_created_idx
  ON public.calls (receiver_id, created_at DESC);
CREATE INDEX IF NOT EXISTS calls_conversation_created_idx
  ON public.calls (conversation_id, created_at DESC);
CREATE INDEX IF NOT EXISTS calls_active_participants_idx
  ON public.calls (caller_id, receiver_id, status)
  WHERE status IN ('ringing', 'accepted');

ALTER TABLE public.calls ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.calls FROM anon, authenticated;
GRANT SELECT ON TABLE public.calls TO authenticated;

CREATE POLICY calls_read_participant
  ON public.calls
  FOR SELECT TO authenticated
  USING (caller_id = auth.uid() OR receiver_id = auth.uid());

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
  UPDATE public.calls
  SET status = 'missed', ended_at = pg_catalog.now(), ended_by = receiver_id
  WHERE status = 'ringing'
    AND created_at < pg_catalog.now() - interval '45 seconds'
    AND (caller_id IN (v_caller_id, p_receiver_id)
      OR receiver_id IN (v_caller_id, p_receiver_id));
  UPDATE public.calls
  SET status = 'failed', ended_at = pg_catalog.now(), ended_by = NULL
  WHERE status = 'accepted'
    AND accepted_at < pg_catalog.now() - interval '24 hours'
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
    UPDATE public.calls SET status = 'accepted', accepted_at = now()
      WHERE id = p_call_id;
  ELSIF p_status IN ('rejected', 'busy')
      AND v_call.receiver_id = v_user_id AND v_call.status = 'ringing' THEN
    UPDATE public.calls
      SET status = p_status, ended_at = now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'missed' AND v_call.status = 'ringing'
      AND (v_call.caller_id = v_user_id OR v_call.receiver_id = v_user_id) THEN
    UPDATE public.calls
      SET status = 'missed', ended_at = now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'cancelled' AND v_call.caller_id = v_user_id
      AND v_call.status = 'ringing' THEN
    UPDATE public.calls
      SET status = 'cancelled', ended_at = now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSIF p_status = 'ended' AND v_call.status = 'accepted' THEN
    UPDATE public.calls
      SET status = 'ended',
          ended_at = now(),
          ended_by = v_user_id,
          duration_seconds = greatest(0, least(coalesce(p_duration_seconds, 0), 86400))
      WHERE id = p_call_id;
  ELSIF p_status = 'failed' AND v_call.status IN ('ringing', 'accepted') THEN
    UPDATE public.calls
      SET status = 'failed', ended_at = now(), ended_by = v_user_id
      WHERE id = p_call_id;
  ELSE
    RAISE EXCEPTION 'Invalid call status transition';
  END IF;
  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_start_call_v1(uuid, text, uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_start_call_v1(uuid, text, uuid, text)
  TO authenticated;
REVOKE ALL ON FUNCTION public.vyom_update_call_status_v1(uuid, text, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_update_call_status_v1(uuid, text, integer)
  TO authenticated;

CREATE POLICY calls_participant_broadcast_read
  ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    extension = 'broadcast'
    AND realtime.topic() LIKE 'vyom_call:%'
    AND payload ->> 'version' = '1'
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
    )
  );

CREATE POLICY calls_participant_broadcast_send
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
            payload ->> 'recipient_user_id' = c.receiver_id::text
            AND c.caller_id = auth.uid()
            AND payload ->> 'event_type' IN (
              'call_offer', 'call_cancelled', 'call_timeout'
            )
          )
          OR (
            payload ->> 'recipient_user_id' = c.caller_id::text
            AND c.receiver_id = auth.uid()
            AND payload ->> 'event_type' IN (
              'call_answer', 'call_accepted', 'call_rejected', 'call_busy'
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
    )
  );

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
      )
    )
  );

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
                'call_offer', 'call_cancelled', 'call_timeout'
              )
            )
            OR (
              payload ->> 'recipient_user_id' = c.caller_id::text
              AND c.receiver_id = auth.uid()
              AND payload ->> 'event_type' IN (
                'call_answer', 'call_accepted', 'call_rejected', 'call_busy'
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
      )
    )
  );

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'calls'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.calls;
  END IF;
END;
$$;

-- VYOM Friend / Connect Requests Schema, RLS, and RPCs
-- Ensures users can safely send, receive, accept, and reject connect requests
-- and automatically open a 1:1 conversation when accepted.

CREATE TABLE IF NOT EXISTS public.friend_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  requester_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'accepted', 'rejected', 'cancelled')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT friend_requests_no_self CHECK (requester_id <> recipient_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS friend_requests_requester_recipient_idx
  ON public.friend_requests (requester_id, recipient_id);

CREATE INDEX IF NOT EXISTS friend_requests_recipient_status_idx
  ON public.friend_requests (recipient_id, status);

ALTER TABLE public.friend_requests ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.friend_requests FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.friend_requests TO authenticated;

DROP POLICY IF EXISTS friend_requests_select_participant ON public.friend_requests;
CREATE POLICY friend_requests_select_participant
  ON public.friend_requests
  FOR SELECT
  TO authenticated
  USING (
    requester_id = (SELECT auth.uid())
    OR recipient_id = (SELECT auth.uid())
  );

DROP POLICY IF EXISTS friend_requests_insert_requester ON public.friend_requests;
CREATE POLICY friend_requests_insert_requester
  ON public.friend_requests
  FOR INSERT
  TO authenticated
  WITH CHECK (
    requester_id = (SELECT auth.uid())
    AND recipient_id <> (SELECT auth.uid())
  );

DROP POLICY IF EXISTS friend_requests_update_participant ON public.friend_requests;
CREATE POLICY friend_requests_update_participant
  ON public.friend_requests
  FOR UPDATE
  TO authenticated
  USING (
    requester_id = (SELECT auth.uid())
    OR recipient_id = (SELECT auth.uid())
  )
  WITH CHECK (
    requester_id = (SELECT auth.uid())
    OR recipient_id = (SELECT auth.uid())
  );

DROP POLICY IF EXISTS friend_requests_delete_requester ON public.friend_requests;
CREATE POLICY friend_requests_delete_requester
  ON public.friend_requests
  FOR DELETE
  TO authenticated
  USING (requester_id = (SELECT auth.uid()));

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
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  IF p_recipient_id IS NULL OR p_recipient_id = v_my_id THEN
    RAISE EXCEPTION 'A different recipient is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = p_recipient_id
  ) THEN
    RAISE EXCEPTION 'Recipient profile does not exist';
  END IF;

  -- If the other user already sent us a pending request, auto-accept it.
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
    'status', 'pending'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.send_friend_request(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid) TO authenticated;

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
  v_conv_id text;
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;

  UPDATE public.friend_requests
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'rejected' END,
      updated_at = pg_catalog.now()
  WHERE id = p_request_id
    AND recipient_id = v_my_id
    AND status = 'pending'
  RETURNING requester_id INTO v_requester_id;

  IF v_requester_id IS NULL THEN
    RAISE EXCEPTION 'Pending connect request not found';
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

  RETURN jsonb_build_object(
    'accepted', false
  );
END;
$$;

REVOKE ALL ON FUNCTION public.respond_friend_request(uuid, boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;

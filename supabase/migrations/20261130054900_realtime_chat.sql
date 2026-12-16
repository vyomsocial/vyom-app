ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS last_active_at timestamptz;

CREATE INDEX IF NOT EXISTS profiles_last_active_at_idx
  ON public.profiles (last_active_at DESC);

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS is_read boolean NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS messages_conversation_created_idx
  ON public.messages (conversation_id, created_at DESC);

CREATE INDEX IF NOT EXISTS messages_unread_by_conversation_idx
  ON public.messages (conversation_id, sender_id)
  WHERE is_read = false;

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

DO $$
DECLARE
  existing_policy record;
BEGIN
  FOR existing_policy IN
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND tablename IN ('conversations', 'messages')
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON %I.%I',
      existing_policy.policyname,
      existing_policy.schemaname,
      existing_policy.tablename
    );
  END LOOP;
END;
$$;

REVOKE ALL ON TABLE public.conversations FROM anon, authenticated;
GRANT SELECT, INSERT ON TABLE public.conversations TO authenticated;
REVOKE ALL ON TABLE public.messages FROM anon, authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.messages TO authenticated;
GRANT UPDATE (is_read) ON TABLE public.messages TO authenticated;

CREATE POLICY conversations_read_participant
  ON public.conversations
  FOR SELECT TO authenticated
  USING (
    participant_a = auth.uid()
    OR participant_b = auth.uid()
  );

CREATE POLICY conversations_create_participant
  ON public.conversations
  FOR INSERT TO authenticated
  WITH CHECK (
    participant_a = auth.uid()
    AND participant_b IS NOT NULL
    AND participant_b <> auth.uid()
  );

CREATE POLICY messages_read_conversation_participant
  ON public.messages
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

CREATE POLICY messages_send_as_conversation_participant
  ON public.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    sender_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

CREATE POLICY messages_mark_incoming_read
  ON public.messages
  FOR UPDATE TO authenticated
  USING (
    sender_id <> auth.uid()
    AND is_read = false
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  )
  WITH CHECK (
    sender_id <> auth.uid()
    AND is_read = true
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

CREATE POLICY messages_delete_own
  ON public.messages
  FOR DELETE TO authenticated
  USING (
    sender_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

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
  lock_key text;
  first_participant uuid;
  second_participant uuid;
BEGIN
  IF my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;
  IF partner_id IS NULL OR partner_id = my_id THEN
    RAISE EXCEPTION 'A different chat participant is required';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = partner_id
  ) THEN
    RAISE EXCEPTION 'The requested chat participant does not exist';
  END IF;

  lock_key := LEAST(my_id::text, partner_id::text)
    || ':' || GREATEST(my_id::text, partner_id::text);
  first_participant := LEAST(my_id, partner_id);
  second_participant := GREATEST(my_id, partner_id);
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext(lock_key)
  );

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

CREATE OR REPLACE FUNCTION public.get_my_chat_inbox()
RETURNS TABLE (
  id text,
  participant_a uuid,
  participant_b uuid,
  created_at timestamptz,
  last_message text,
  last_message_at timestamptz,
  unread_count bigint
)
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = ''
AS $$
  SELECT
    c.id,
    c.participant_a,
    c.participant_b,
    c.created_at,
    latest.content,
    latest.created_at,
    COALESCE(unread.total, 0)
  FROM public.conversations c
  LEFT JOIN LATERAL (
    SELECT m.content, m.created_at
    FROM public.messages m
    WHERE m.conversation_id = c.id
    ORDER BY m.created_at DESC
    LIMIT 1
  ) latest ON true
  LEFT JOIN LATERAL (
    SELECT pg_catalog.count(*) AS total
    FROM public.messages m
    WHERE m.conversation_id = c.id
      AND m.sender_id <> auth.uid()
      AND m.is_read = false
  ) unread ON true
  WHERE c.participant_a = auth.uid()
     OR c.participant_b = auth.uid()
  ORDER BY COALESCE(latest.created_at, c.created_at) DESC
  LIMIT 50;
$$;

REVOKE ALL ON FUNCTION public.get_my_chat_inbox()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_chat_inbox()
  TO authenticated;

CREATE OR REPLACE FUNCTION public.touch_my_presence()
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  touched_at timestamptz;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required';
  END IF;

  UPDATE public.profiles
  SET last_active_at = pg_catalog.now()
  WHERE id = auth.uid()
  RETURNING last_active_at INTO touched_at;

  IF touched_at IS NULL THEN
    RAISE EXCEPTION 'Current user profile was not found';
  END IF;
  RETURN touched_at;
END;
$$;

REVOKE ALL ON FUNCTION public.touch_my_presence()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.touch_my_presence()
  TO authenticated;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'messages'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.messages;
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'conversations'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.conversations;
  END IF;
END;
$$;

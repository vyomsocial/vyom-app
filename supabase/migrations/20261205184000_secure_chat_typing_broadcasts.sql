-- Typing broadcasts carry state only. Persisted messages are delivered through
-- the RLS-protected public.messages Postgres Changes stream.

DROP POLICY IF EXISTS chat_typing_authorized_read_v1 ON realtime.messages;
DROP POLICY IF EXISTS chat_typing_authorized_insert_v1 ON realtime.messages;
DROP POLICY IF EXISTS chat_typing_read_guard_v1 ON realtime.messages;
DROP POLICY IF EXISTS chat_typing_insert_guard_v1 ON realtime.messages;

CREATE POLICY chat_typing_authorized_read_v1
  ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    extension = 'broadcast'
    AND realtime.topic() ~
      '^typing:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = substring(realtime.topic() FROM 8)
        AND (
          (
            c.participant_a = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_b)
          )
          OR (
            c.participant_b = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_a)
          )
        )
    )
  );

CREATE POLICY chat_typing_authorized_insert_v1
  ON realtime.messages
  FOR INSERT TO authenticated
  WITH CHECK (
    extension = 'broadcast'
    AND private
    AND realtime.topic() ~
      '^typing:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
    AND jsonb_typeof(payload -> 'is_typing') = 'boolean'
    AND payload = jsonb_build_object('is_typing', payload -> 'is_typing')
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = substring(realtime.topic() FROM 8)
        AND (
          (
            c.participant_a = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_b)
          )
          OR (
            c.participant_b = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_a)
          )
        )
    )
  );

CREATE POLICY chat_typing_read_guard_v1
  ON realtime.messages
  AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    extension <> 'broadcast'
    OR realtime.topic() !~ '^typing:'
    OR (
      EXISTS (
        SELECT 1
        FROM public.conversations c
        WHERE c.id = substring(realtime.topic() FROM 8)
          AND (
            (
              c.participant_a = auth.uid()
              AND public.vyom_can_message_user_v1(c.participant_b)
            )
            OR (
              c.participant_b = auth.uid()
              AND public.vyom_can_message_user_v1(c.participant_a)
            )
          )
      )
    )
  );

CREATE POLICY chat_typing_insert_guard_v1
  ON realtime.messages
  AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    extension <> 'broadcast'
    OR realtime.topic() !~ '^typing:'
    OR (
      private
      AND realtime.topic() ~
        '^typing:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'
      AND jsonb_typeof(payload -> 'is_typing') = 'boolean'
      AND payload = jsonb_build_object('is_typing', payload -> 'is_typing')
      AND EXISTS (
        SELECT 1
        FROM public.conversations c
        WHERE c.id = substring(realtime.topic() FROM 8)
          AND (
            (
              c.participant_a = auth.uid()
              AND public.vyom_can_message_user_v1(c.participant_b)
            )
            OR (
              c.participant_b = auth.uid()
              AND public.vyom_can_message_user_v1(c.participant_a)
            )
          )
      )
    )
  );

-- Typing subscriptions must be private as well as participant-authorized.
-- Recreate only the two existing typing read policies.

DROP POLICY IF EXISTS chat_typing_authorized_read_v1 ON realtime.messages;
CREATE POLICY chat_typing_authorized_read_v1
  ON realtime.messages
  FOR SELECT TO authenticated
  USING (
    extension = 'broadcast'
    AND private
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

DROP POLICY IF EXISTS chat_typing_read_guard_v1 ON realtime.messages;
CREATE POLICY chat_typing_read_guard_v1
  ON realtime.messages
  AS RESTRICTIVE
  FOR SELECT TO authenticated
  USING (
    extension <> 'broadcast'
    OR realtime.topic() !~ '^typing:'
    OR (
      private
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

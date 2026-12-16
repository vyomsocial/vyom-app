-- Recreate only the chat call-signal guards from the P0 migration.
-- Keeping this forward-only avoids editing a migration that may be applied.

DROP POLICY IF EXISTS calls_chat_authorization_read_guard_v1
  ON realtime.messages;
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

DROP POLICY IF EXISTS calls_chat_authorization_send_guard_v1
  ON realtime.messages;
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

-- Blocking hides the existing conversation and message history for both users.
-- Records are retained; existing inbox and Realtime queries are filtered by RLS.

DROP POLICY IF EXISTS conversations_read_participant
  ON public.conversations;
DROP POLICY IF EXISTS conversations_read_authorized_participant_v2
  ON public.conversations;
CREATE POLICY conversations_read_authorized_participant_v2
  ON public.conversations
  FOR SELECT TO authenticated
  USING (
    (
      participant_a = (SELECT auth.uid())
      AND public.vyom_can_message_user_v1(participant_b)
    )
    OR
    (
      participant_b = (SELECT auth.uid())
      AND public.vyom_can_message_user_v1(participant_a)
    )
  );

DROP POLICY IF EXISTS messages_read_conversation_participant
  ON public.messages;
DROP POLICY IF EXISTS messages_read_authorized_conversation_v2
  ON public.messages;
CREATE POLICY messages_read_authorized_conversation_v2
  ON public.messages
  FOR SELECT TO authenticated
  USING (
    EXISTS (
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

DROP POLICY IF EXISTS messages_mark_incoming_read
  ON public.messages;
CREATE POLICY messages_mark_incoming_read
  ON public.messages
  FOR UPDATE TO authenticated
  USING (
    sender_id <> (SELECT auth.uid())
    AND is_read = false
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
  )
  WITH CHECK (
    sender_id <> (SELECT auth.uid())
    AND is_read = true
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

DROP POLICY IF EXISTS messages_delete_own
  ON public.messages;
CREATE POLICY messages_delete_own
  ON public.messages
  FOR DELETE TO authenticated
  USING (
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

NOTIFY pgrst, 'reload schema';

CREATE TABLE IF NOT EXISTS public.chat_media_cleanup_queue (
  media_id uuid PRIMARY KEY REFERENCES public.media_assets(id) ON DELETE CASCADE,
  conversation_id text NOT NULL,
  requested_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'completed')),
  requested_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  completed_at timestamptz
);

ALTER TABLE public.chat_media_cleanup_queue ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.chat_media_cleanup_queue FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.chat_media_cleanup_queue TO service_role;

CREATE OR REPLACE FUNCTION public.delete_conversation_messages_v1(
  p_conversation_id text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND (c.participant_a = v_my_id OR c.participant_b = v_my_id)
  ) THEN
    RAISE EXCEPTION 'Conversation not found or access denied';
  END IF;

  INSERT INTO public.chat_media_cleanup_queue (
    media_id,
    conversation_id,
    requested_by,
    status,
    requested_at,
    completed_at
  )
  SELECT DISTINCT
    ma.id,
    p_conversation_id,
    v_my_id,
    'pending',
    pg_catalog.now(),
    NULL
  FROM public.messages m
  JOIN public.media_assets ma
    ON ma.purpose = 'chat_attachment'
   AND ma.status = 'ready'
   AND pg_catalog.strpos(
     m.content,
     'r2://' || ma.owner_id::text || '/' || ma.id::text
   ) > 0
  WHERE m.conversation_id = p_conversation_id
    AND NOT EXISTS (
      SELECT 1
      FROM public.messages other_message
      WHERE other_message.conversation_id <> p_conversation_id
        AND pg_catalog.strpos(
          other_message.content,
          'r2://' || ma.owner_id::text || '/' || ma.id::text
        ) > 0
    )
  ON CONFLICT (media_id) DO UPDATE
  SET conversation_id = EXCLUDED.conversation_id,
      requested_by = EXCLUDED.requested_by,
      status = 'pending',
      requested_at = pg_catalog.now(),
      completed_at = NULL;

  DELETE FROM public.messages
  WHERE conversation_id = p_conversation_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_conversation_messages_v1(text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_conversation_messages_v1(text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

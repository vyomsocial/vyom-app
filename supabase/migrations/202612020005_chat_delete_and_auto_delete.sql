-- VYOM Chat: Delete Conversation & Automatic Disappearing Messages Timer

ALTER TABLE public.conversations
  ADD COLUMN IF NOT EXISTS auto_delete_hours integer
    CHECK (auto_delete_hours IS NULL OR auto_delete_hours IN (1, 24, 168, 720));

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS expires_at timestamptz;

CREATE INDEX IF NOT EXISTS messages_expires_at_idx
  ON public.messages (expires_at)
  WHERE expires_at IS NOT NULL;

CREATE OR REPLACE FUNCTION public.vyom_set_message_expiry()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_hours integer;
BEGIN
  SELECT c.auto_delete_hours
  INTO v_hours
  FROM public.conversations c
  WHERE c.id = NEW.conversation_id;

  IF v_hours IS NOT NULL AND v_hours > 0 THEN
    NEW.expires_at := COALESCE(NEW.created_at, pg_catalog.now())
      + pg_catalog.make_interval(hours => v_hours);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_vyom_set_message_expiry ON public.messages;
CREATE TRIGGER trg_vyom_set_message_expiry
  BEFORE INSERT ON public.messages
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_set_message_expiry();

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

  DELETE FROM public.messages
  WHERE conversation_id = p_conversation_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_conversation_messages_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_conversation_messages_v1(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.set_conversation_auto_delete_v1(
  p_conversation_id text,
  p_hours integer DEFAULT NULL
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
  IF p_hours IS NOT NULL AND p_hours NOT IN (1, 24, 168, 720) THEN
    RAISE EXCEPTION 'Unsupported auto-delete interval';
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND (c.participant_a = v_my_id OR c.participant_b = v_my_id)
  ) THEN
    RAISE EXCEPTION 'Conversation not found or access denied';
  END IF;

  UPDATE public.conversations
  SET auto_delete_hours = p_hours
  WHERE id = p_conversation_id;

  DELETE FROM public.messages
  WHERE conversation_id = p_conversation_id
    AND expires_at IS NOT NULL
    AND expires_at <= pg_catalog.now();

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.set_conversation_auto_delete_v1(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_conversation_auto_delete_v1(text, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.purge_expired_messages_v1(
  p_conversation_id text
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_deleted integer := 0;
BEGIN
  IF v_my_id IS NULL THEN
    RETURN 0;
  END IF;
  IF NOT EXISTS (
    SELECT 1
    FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND (c.participant_a = v_my_id OR c.participant_b = v_my_id)
  ) THEN
    RETURN 0;
  END IF;

  DELETE FROM public.messages
  WHERE conversation_id = p_conversation_id
    AND expires_at IS NOT NULL
    AND expires_at <= pg_catalog.now();
  GET DIAGNOSTICS v_deleted = ROW_COUNT;
  RETURN v_deleted;
END;
$$;

REVOKE ALL ON FUNCTION public.purge_expired_messages_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.purge_expired_messages_v1(text) TO authenticated;

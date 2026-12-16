-- HelpDesk ticket categories, priority routing, private replies, and admin response RPC.

ALTER TABLE public.support_tickets
  ADD COLUMN IF NOT EXISTS subject text NOT NULL DEFAULT 'Support request',
  ADD COLUMN IF NOT EXISTS category text NOT NULL DEFAULT 'general',
  ADD COLUMN IF NOT EXISTS account_context text NOT NULL DEFAULT 'personal',
  ADD COLUMN IF NOT EXISTS age_band text NOT NULL DEFAULT 'prefer_not_to_say',
  ADD COLUMN IF NOT EXISTS priority text NOT NULL DEFAULT 'normal',
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT pg_catalog.now();

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conname = 'support_tickets_subject_length_check'
      AND conrelid = 'public.support_tickets'::regclass
  ) THEN
    ALTER TABLE public.support_tickets
      ADD CONSTRAINT support_tickets_subject_length_check
      CHECK (length(btrim(subject)) BETWEEN 4 AND 140);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conname = 'support_tickets_category_check'
      AND conrelid = 'public.support_tickets'::regclass
  ) THEN
    ALTER TABLE public.support_tickets
      ADD CONSTRAINT support_tickets_category_check
      CHECK (category IN (
        'general', 'personal_account', 'creator_account', 'account_claim',
        'child_safety', 'privacy', 'billing', 'technical', 'advertising', 'other'
      ));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conname = 'support_tickets_account_context_check'
      AND conrelid = 'public.support_tickets'::regclass
  ) THEN
    ALTER TABLE public.support_tickets
      ADD CONSTRAINT support_tickets_account_context_check
      CHECK (account_context IN ('personal', 'creator', 'not_applicable'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conname = 'support_tickets_age_band_check'
      AND conrelid = 'public.support_tickets'::regclass
  ) THEN
    ALTER TABLE public.support_tickets
      ADD CONSTRAINT support_tickets_age_band_check
      CHECK (age_band IN ('under_18', '18_plus', 'prefer_not_to_say'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_catalog.pg_constraint
    WHERE conname = 'support_tickets_priority_check'
      AND conrelid = 'public.support_tickets'::regclass
  ) THEN
    ALTER TABLE public.support_tickets
      ADD CONSTRAINT support_tickets_priority_check
      CHECK (priority IN ('normal', 'urgent'));
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.set_support_ticket_priority_v1()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  NEW.priority := CASE
    WHEN NEW.age_band = 'under_18' OR NEW.category = 'child_safety' THEN 'urgent'
    ELSE 'normal'
  END;
  NEW.updated_at := pg_catalog.now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS support_ticket_priority_before_write
  ON public.support_tickets;
CREATE TRIGGER support_ticket_priority_before_write
  BEFORE INSERT OR UPDATE OF category, age_band
  ON public.support_tickets
  FOR EACH ROW
  EXECUTE FUNCTION public.set_support_ticket_priority_v1();

CREATE INDEX IF NOT EXISTS support_tickets_priority_updated_idx
  ON public.support_tickets (priority, updated_at DESC);
CREATE INDEX IF NOT EXISTS support_tickets_category_updated_idx
  ON public.support_tickets (category, updated_at DESC);

REVOKE INSERT ON TABLE public.support_tickets FROM authenticated;
GRANT INSERT (user_id, message, subject, category, account_context, age_band)
  ON TABLE public.support_tickets TO authenticated;

CREATE TABLE IF NOT EXISTS public.support_ticket_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  sender_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  sender_type text NOT NULL CHECK (sender_type IN ('member', 'admin')),
  message text NOT NULL CHECK (length(btrim(message)) BETWEEN 2 AND 2000),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS support_ticket_messages_thread_idx
  ON public.support_ticket_messages (ticket_id, created_at, id);

ALTER TABLE public.support_ticket_messages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.support_ticket_messages FROM PUBLIC, anon;
GRANT SELECT, INSERT ON TABLE public.support_ticket_messages TO authenticated;

DROP POLICY IF EXISTS support_ticket_messages_select_own
  ON public.support_ticket_messages;
CREATE POLICY support_ticket_messages_select_own
  ON public.support_ticket_messages
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.support_tickets AS ticket
      WHERE ticket.id = support_ticket_messages.ticket_id
        AND ticket.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS support_ticket_messages_insert_own
  ON public.support_ticket_messages;
CREATE POLICY support_ticket_messages_insert_own
  ON public.support_ticket_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    sender_type = 'member'
    AND sender_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.support_tickets AS ticket
      WHERE ticket.id = support_ticket_messages.ticket_id
        AND ticket.user_id = auth.uid()
        AND ticket.status <> 'resolved'
    )
  );

CREATE OR REPLACE FUNCTION public.touch_support_ticket_on_message_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.support_tickets
  SET updated_at = pg_catalog.now()
  WHERE id = NEW.ticket_id;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS support_ticket_message_touch_ticket
  ON public.support_ticket_messages;
CREATE TRIGGER support_ticket_message_touch_ticket
  AFTER INSERT ON public.support_ticket_messages
  FOR EACH ROW
  EXECUTE FUNCTION public.touch_support_ticket_on_message_v1();

CREATE OR REPLACE FUNCTION public.admin_reply_support_ticket_v1(
  p_ticket_id uuid,
  p_admin_user_id uuid,
  p_message text,
  p_status text,
  p_request_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_ticket public.support_tickets%ROWTYPE;
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Authorized admin server credentials required'
      USING errcode = '42501';
  END IF;
  IF p_admin_user_id IS NULL OR p_request_id IS NULL
     OR length(btrim(coalesce(p_message, ''))) NOT BETWEEN 2 AND 2000
     OR p_status NOT IN ('open', 'in_progress', 'resolved') THEN
    RAISE EXCEPTION 'Invalid support ticket reply'
      USING errcode = '22023';
  END IF;

  SELECT * INTO v_ticket
  FROM public.support_tickets
  WHERE id = p_ticket_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_found');
  END IF;

  INSERT INTO public.support_ticket_messages(
    ticket_id, sender_id, sender_type, message
  )
  VALUES (p_ticket_id, p_admin_user_id, 'admin', btrim(p_message));

  UPDATE public.support_tickets
  SET status = p_status, updated_at = pg_catalog.now()
  WHERE id = p_ticket_id;

  INSERT INTO public.admin_audit_logs(
    request_id, admin_user_id, action, target_user_id,
    previous_state, new_state, result, reason
  )
  VALUES (
    p_request_id,
    p_admin_user_id,
    'support_ticket_replied',
    v_ticket.user_id,
    jsonb_build_object(
      'ticket_id', p_ticket_id,
      'status', v_ticket.status,
      'priority', v_ticket.priority
    ),
    jsonb_build_object(
      'ticket_id', p_ticket_id,
      'status', p_status,
      'priority', v_ticket.priority
    ),
    'success',
    'HelpDesk response sent'
  );

  RETURN jsonb_build_object(
    'ok', true,
    'ticket_id', p_ticket_id,
    'status', p_status,
    'request_id', p_request_id
  );
END;
$$;

REVOKE ALL ON FUNCTION public.set_support_ticket_priority_v1()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.touch_support_ticket_on_message_v1()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.admin_reply_support_ticket_v1(
  uuid, uuid, text, text, uuid
) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_reply_support_ticket_v1(
  uuid, uuid, text, text, uuid
) TO service_role;

NOTIFY pgrst, 'reload schema';

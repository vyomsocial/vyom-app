-- Complete VYOM Support & Helpdesk Ticketing System
-- Idempotent migration supporting fresh creation or upgrade from earlier drafts.

CREATE SEQUENCE IF NOT EXISTS public.support_ticket_number_seq START 1001;

CREATE TABLE IF NOT EXISTS public.support_tickets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  ticket_number text UNIQUE,
  subject text NOT NULL DEFAULT 'Support request',
  category text NOT NULL DEFAULT 'general',
  account_context text NOT NULL DEFAULT 'personal',
  age_band text NOT NULL DEFAULT '18_plus',
  message text NOT NULL DEFAULT '',
  priority text NOT NULL DEFAULT 'normal',
  status text NOT NULL DEFAULT 'open',
  assigned_admin_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  attachment_urls text[] NOT NULL DEFAULT '{}'::text[],
  resolved_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.support_tickets
  ADD COLUMN IF NOT EXISTS ticket_number text,
  ADD COLUMN IF NOT EXISTS subject text NOT NULL DEFAULT 'Support request',
  ADD COLUMN IF NOT EXISTS category text NOT NULL DEFAULT 'general',
  ADD COLUMN IF NOT EXISTS account_context text NOT NULL DEFAULT 'personal',
  ADD COLUMN IF NOT EXISTS age_band text NOT NULL DEFAULT '18_plus',
  ADD COLUMN IF NOT EXISTS priority text NOT NULL DEFAULT 'normal',
  ADD COLUMN IF NOT EXISTS status text NOT NULL DEFAULT 'open',
  ADD COLUMN IF NOT EXISTS assigned_admin_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS attachment_urls text[] NOT NULL DEFAULT '{}'::text[],
  ADD COLUMN IF NOT EXISTS resolved_at timestamptz,
  ADD COLUMN IF NOT EXISTS closed_at timestamptz,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT pg_catalog.now();

-- Expand category, priority, and status constraints cleanly.
ALTER TABLE public.support_tickets
  DROP CONSTRAINT IF EXISTS support_tickets_category_check,
  DROP CONSTRAINT IF EXISTS support_tickets_priority_check,
  DROP CONSTRAINT IF EXISTS support_tickets_status_check;

ALTER TABLE public.support_tickets
  ADD CONSTRAINT support_tickets_category_check
  CHECK (category IN (
    'general', 'personal_account', 'creator_account', 'account_claim',
    'child_safety', 'privacy', 'billing', 'technical', 'advertising', 'other',
    'account_login', 'profile_issues', 'payments_subscriptions',
    'chat_messaging', 'voice_video_calling', 'explore_discover',
    'communities', 'vibe_posts', 'privacy_security', 'report_problem'
  ));

ALTER TABLE public.support_tickets
  ADD CONSTRAINT support_tickets_priority_check
  CHECK (priority IN ('low', 'normal', 'high', 'urgent'));

ALTER TABLE public.support_tickets
  ADD CONSTRAINT support_tickets_status_check
  CHECK (status IN ('open', 'in_progress', 'waiting_for_user', 'resolved', 'closed'));

CREATE UNIQUE INDEX IF NOT EXISTS support_tickets_ticket_number_uidx
  ON public.support_tickets (ticket_number)
  WHERE ticket_number IS NOT NULL;

CREATE INDEX IF NOT EXISTS support_tickets_user_updated_idx
  ON public.support_tickets (user_id, updated_at DESC);

CREATE OR REPLACE FUNCTION public.prepare_support_ticket_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.ticket_number IS NULL OR pg_catalog.btrim(NEW.ticket_number) = '' THEN
      NEW.ticket_number := 'VYOM-' || pg_catalog.to_char(pg_catalog.now(), 'YYYY') || '-' ||
        pg_catalog.lpad(pg_catalog.nextval('public.support_ticket_number_seq')::text, 6, '0');
    END IF;
    NEW.status := 'open';
    IF NEW.age_band = 'under_18' OR NEW.category = 'child_safety' THEN
      NEW.priority := 'urgent';
    END IF;
  END IF;
  NEW.updated_at := pg_catalog.now();
  IF NEW.status = 'resolved' AND NEW.resolved_at IS NULL THEN
    NEW.resolved_at := pg_catalog.now();
  END IF;
  IF NEW.status = 'closed' AND NEW.closed_at IS NULL THEN
    NEW.closed_at := pg_catalog.now();
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS support_ticket_priority_before_write ON public.support_tickets;
DROP TRIGGER IF EXISTS prepare_support_ticket_before_write ON public.support_tickets;
CREATE TRIGGER prepare_support_ticket_before_write
  BEFORE INSERT OR UPDATE
  ON public.support_tickets
  FOR EACH ROW
  EXECUTE FUNCTION public.prepare_support_ticket_v1();

ALTER TABLE public.support_tickets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.support_tickets FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.support_tickets TO authenticated;
GRANT INSERT (user_id, subject, category, account_context, age_band, message, priority, attachment_urls)
  ON TABLE public.support_tickets TO authenticated;

DROP POLICY IF EXISTS support_tickets_insert_own ON public.support_tickets;
CREATE POLICY support_tickets_insert_own
  ON public.support_tickets
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS support_tickets_select_own_or_admin ON public.support_tickets;
CREATE POLICY support_tickets_select_own_or_admin
  ON public.support_tickets
  FOR SELECT TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR public.admin_has_permission(auth.uid(), 'support.read')
  );

DROP POLICY IF EXISTS support_tickets_admin_update ON public.support_tickets;
CREATE POLICY support_tickets_admin_update
  ON public.support_tickets
  FOR UPDATE TO authenticated
  USING (public.admin_has_permission(auth.uid(), 'support.respond'))
  WITH CHECK (public.admin_has_permission(auth.uid(), 'support.respond'));

-- Support Ticket Messages
CREATE TABLE IF NOT EXISTS public.support_ticket_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  sender_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  sender_type text NOT NULL CHECK (sender_type IN ('member', 'admin')),
  message text NOT NULL CHECK (pg_catalog.char_length(pg_catalog.btrim(message)) BETWEEN 2 AND 2000),
  attachment_url text,
  is_internal_note boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.support_ticket_messages
  ADD COLUMN IF NOT EXISTS attachment_url text,
  ADD COLUMN IF NOT EXISTS is_internal_note boolean NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS support_ticket_messages_thread_idx
  ON public.support_ticket_messages (ticket_id, created_at, id);

ALTER TABLE public.support_ticket_messages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.support_ticket_messages FROM PUBLIC, anon;
GRANT SELECT, INSERT ON TABLE public.support_ticket_messages TO authenticated;

DROP POLICY IF EXISTS support_ticket_messages_select_own ON public.support_ticket_messages;
CREATE POLICY support_ticket_messages_select_own
  ON public.support_ticket_messages
  FOR SELECT TO authenticated
  USING (
    (
      is_internal_note = false
      AND EXISTS (
        SELECT 1 FROM public.support_tickets t
        WHERE t.id = support_ticket_messages.ticket_id
          AND t.user_id = (SELECT auth.uid())
      )
    )
    OR public.admin_has_permission(auth.uid(), 'support.read')
  );

DROP POLICY IF EXISTS support_ticket_messages_insert_member_or_admin ON public.support_ticket_messages;
CREATE POLICY support_ticket_messages_insert_member_or_admin
  ON public.support_ticket_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    (
      sender_id = (SELECT auth.uid())
      AND sender_type = 'member'
      AND is_internal_note = false
      AND EXISTS (
        SELECT 1 FROM public.support_tickets t
        WHERE t.id = support_ticket_messages.ticket_id
          AND t.user_id = (SELECT auth.uid())
          AND t.status <> 'closed'
      )
    )
    OR public.admin_has_permission(auth.uid(), 'support.respond')
  );

-- Ticket Event Audit History
CREATE TABLE IF NOT EXISTS public.support_ticket_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ticket_id uuid NOT NULL REFERENCES public.support_tickets(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL,
  old_value text,
  new_value text,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS support_ticket_events_ticket_idx
  ON public.support_ticket_events (ticket_id, created_at DESC);

ALTER TABLE public.support_ticket_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.support_ticket_events FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.support_ticket_events TO authenticated;

DROP POLICY IF EXISTS support_ticket_events_admin_read ON public.support_ticket_events;
CREATE POLICY support_ticket_events_admin_read
  ON public.support_ticket_events
  FOR SELECT TO authenticated
  USING (public.admin_has_permission(auth.uid(), 'support.read'));

-- Member reply trigger: moves waiting_for_user -> in_progress & updates timestamp.
CREATE OR REPLACE FUNCTION public.handle_support_message_insert_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_ticket_owner uuid;
  v_ticket_number text;
BEGIN
  SELECT user_id, ticket_number INTO v_ticket_owner, v_ticket_number
  FROM public.support_tickets
  WHERE id = NEW.ticket_id;

  UPDATE public.support_tickets
  SET
    status = CASE
      WHEN NEW.sender_type = 'member' AND status = 'waiting_for_user' THEN 'in_progress'
      ELSE status
    END,
    updated_at = pg_catalog.now()
  WHERE id = NEW.ticket_id;

  IF NEW.sender_type = 'admin' AND NEW.is_internal_note = false AND v_ticket_owner IS NOT NULL THEN
    INSERT INTO public.user_notifications (
      user_id, event_type, title, body, actor_id, entity_id, read_at
    )
    VALUES (
      v_ticket_owner,
      'support_reply',
      'Support Update',
      'You have a new reply on ticket ' || COALESCE(v_ticket_number, NEW.ticket_id::text) || '.',
      NEW.sender_id,
      NEW.ticket_id::text,
      NULL
    );
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS support_message_after_insert ON public.support_ticket_messages;
CREATE TRIGGER support_message_after_insert
  AFTER INSERT
  ON public.support_ticket_messages
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_support_message_insert_v1();

-- Reopen resolved ticket RPC for ticket owner
CREATE OR REPLACE FUNCTION public.reopen_my_support_ticket_v1(p_ticket_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_status text;
BEGIN
  IF v_uid IS NULL OR p_ticket_id IS NULL THEN
    RAISE EXCEPTION 'Authentication and ticket ID are required'
      USING ERRCODE = '42501';
  END IF;

  SELECT status INTO v_status
  FROM public.support_tickets
  WHERE id = p_ticket_id AND user_id = v_uid;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Support ticket not found'
      USING ERRCODE = 'P0002';
  END IF;

  IF v_status <> 'resolved' THEN
    RAISE EXCEPTION 'Only resolved tickets can be reopened'
      USING ERRCODE = '22023';
  END IF;

  UPDATE public.support_tickets
  SET status = 'open', resolved_at = NULL, updated_at = pg_catalog.now()
  WHERE id = p_ticket_id;

  INSERT INTO public.support_ticket_events (ticket_id, actor_id, event_type, old_value, new_value)
  VALUES (p_ticket_id, v_uid, 'reopened', 'resolved', 'open');

  RETURN jsonb_build_object('ok', true, 'status', 'open');
END;
$$;

REVOKE ALL ON FUNCTION public.reopen_my_support_ticket_v1(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reopen_my_support_ticket_v1(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';

BEGIN;

CREATE OR REPLACE FUNCTION public.admin_add_support_note_v1(
  p_ticket_id uuid,
  p_admin_user_id uuid,
  p_message text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_ticket public.support_tickets;
  v_message_id uuid;
BEGIN
  IF NOT public.admin_has_permission(p_admin_user_id, 'support.respond') THEN
    RAISE EXCEPTION 'Support respond permission required'
      USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_ticket
  FROM public.support_tickets
  WHERE id = p_ticket_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_found');
  END IF;
  IF pg_catalog.char_length(pg_catalog.btrim(p_message)) NOT BETWEEN 2 AND 2000 THEN
    RAISE EXCEPTION 'Invalid internal note'
      USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.support_ticket_messages(
    ticket_id, sender_id, sender_type, message, is_internal_note
  )
  VALUES (
    p_ticket_id, p_admin_user_id, 'admin', pg_catalog.btrim(p_message), true
  )
  RETURNING id INTO v_message_id;

  INSERT INTO public.support_ticket_events(
    ticket_id, actor_id, event_type, old_value, new_value
  )
  VALUES (
    p_ticket_id, p_admin_user_id, 'internal_note_added', NULL, v_message_id::text
  );

  RETURN jsonb_build_object('ok', true, 'message_id', v_message_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_support_ticket_status_v1(
  p_ticket_id uuid,
  p_admin_user_id uuid,
  p_status text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_ticket public.support_tickets;
  v_previous text;
BEGIN
  IF NOT public.admin_has_permission(p_admin_user_id, 'support.respond') THEN
    RAISE EXCEPTION 'Support respond permission required'
      USING ERRCODE = '42501';
  END IF;
  IF p_status NOT IN ('open', 'in_progress', 'waiting_for_user', 'resolved', 'closed') THEN
    RAISE EXCEPTION 'Invalid support ticket status'
      USING ERRCODE = '22023';
  END IF;

  SELECT * INTO v_ticket
  FROM public.support_tickets
  WHERE id = p_ticket_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_found');
  END IF;
  v_previous := v_ticket.status;

  UPDATE public.support_tickets
  SET status = p_status,
      updated_at = pg_catalog.now(),
      resolved_at = CASE WHEN p_status = 'resolved' THEN pg_catalog.now() ELSE NULL END
  WHERE id = p_ticket_id;

  INSERT INTO public.support_ticket_events(
    ticket_id, actor_id, event_type, old_value, new_value
  )
  VALUES (
    p_ticket_id, p_admin_user_id, 'status_changed', v_previous, p_status
  );

  RETURN jsonb_build_object('ok', true, 'status', p_status);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_add_support_note_v1(uuid, uuid, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_add_support_note_v1(uuid, uuid, text)
  TO service_role;

REVOKE ALL ON FUNCTION public.admin_update_support_ticket_status_v1(uuid, uuid, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_update_support_ticket_status_v1(uuid, uuid, text)
  TO service_role;

NOTIFY pgrst, 'reload schema';
COMMIT;

-- Grant EXECUTE on admin_has_permission(uuid, text) to authenticated so
-- RLS policies on support_tickets, support_ticket_messages, and
-- support_ticket_events can evaluate the admin branch without raising
-- `permission denied for function admin_has_permission`.
-- The function body itself returns false unless auth.role() = 'service_role'.
GRANT EXECUTE ON FUNCTION public.admin_has_permission(uuid, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

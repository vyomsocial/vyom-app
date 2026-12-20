REVOKE ALL ON TABLE public.conversation_participants FROM PUBLIC;
REVOKE ALL ON TABLE public.conversation_participants FROM anon;
REVOKE ALL ON TABLE public.conversation_participants FROM authenticated;
REVOKE ALL ON TABLE public.conversation_participants FROM service_role;
GRANT SELECT ON TABLE public.conversation_participants TO authenticated, service_role;

CREATE VIEW public.conversation_participants
WITH (security_invoker = true)
AS
SELECT
  c.id AS conversation_id,
  c.participant_a AS user_id
FROM public.conversations AS c
UNION ALL
SELECT
  c.id AS conversation_id,
  c.participant_b AS user_id
FROM public.conversations AS c;

REVOKE ALL ON TABLE public.conversation_participants FROM PUBLIC;
REVOKE ALL ON TABLE public.conversation_participants FROM anon;
GRANT SELECT ON TABLE public.conversation_participants TO authenticated, service_role;

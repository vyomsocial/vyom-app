-- Retained conversations must not authorize profile disclosure after a block.
-- Preserve the existing RPC signature and public-facing fields for the chat UI.

CREATE OR REPLACE FUNCTION public.get_chat_partner_profiles_v1(
  p_partner_ids uuid[]
)
RETURNS TABLE(
  id uuid,
  first_name text,
  full_name text,
  age int,
  avatar_url text,
  avatar_urls text[],
  last_active_at timestamptz,
  is_verified boolean,
  compatibility_score numeric,
  is_official boolean,
  is_premium boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p.id,
    p.first_name,
    p.full_name,
    p.age,
    p.avatar_url,
    p.avatar_urls,
    p.last_active_at,
    p.is_verified,
    p.compatibility_score,
    p.is_official,
    p.is_premium
  FROM public.profiles p
  WHERE auth.uid() IS NOT NULL
    AND p.id = ANY(p_partner_ids)
    AND public.vyom_can_message_user_v1(p.id)
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE (c.participant_a = auth.uid() AND c.participant_b = p.id)
         OR (c.participant_b = auth.uid() AND c.participant_a = p.id)
    );
$$;

REVOKE ALL ON FUNCTION public.get_chat_partner_profiles_v1(uuid[])
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_chat_partner_profiles_v1(uuid[])
  TO authenticated;

NOTIFY pgrst, 'reload schema';

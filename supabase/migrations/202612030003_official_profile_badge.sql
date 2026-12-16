-- Add is_official flag to public.profiles and expose it in discoverable_profiles_v2 & get_chat_partner_profiles_v1.
-- Mark vyomempire@gmail.com as the official VYOM profile with verified gold status.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_official boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS is_premium boolean NOT NULL DEFAULT false;

-- Prevent clients from self-assigning is_official.
REVOKE UPDATE (is_official) ON public.profiles FROM anon, authenticated;

-- Mark vyomempire@gmail.com as verified & official.
UPDATE public.profiles p
SET is_official = true,
    is_verified = true,
    updated_at = now()
FROM auth.users u
WHERE p.id = u.id
  AND lower(u.email) = 'vyomempire@gmail.com';

-- Append is_official to discoverable_profiles_v2 (preserving all existing columns & order).
CREATE OR REPLACE VIEW public.discoverable_profiles_v2 AS
SELECT
  id,
  CASE
    WHEN (profile_field_sources ->> 'first_name') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN first_name
    ELSE NULL::text
  END AS first_name,
  CASE
    WHEN (profile_field_sources ->> 'age') = 'USER PROVIDED' THEN age
    ELSE NULL::integer
  END AS age,
  CASE
    WHEN (profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN gender
    ELSE NULL::text
  END AS gender,
  CASE
    WHEN (profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN bio
    ELSE NULL::text
  END AS bio,
  CASE
    WHEN (profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN profession
    ELSE NULL::text
  END AS profession,
  CASE
    WHEN (profile_field_sources ->> 'company') = 'USER PROVIDED' THEN company
    ELSE NULL::text
  END AS company,
  CASE
    WHEN (profile_field_sources ->> 'city') = 'USER PROVIDED' THEN city
    ELSE NULL::text
  END AS city,
  CASE
    WHEN (profile_field_sources ->> 'avatar_urls') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN avatar_urls
    ELSE '{}'::text[]
  END AS avatar_urls,
  CASE
    WHEN (profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN archetype
    ELSE NULL::text
  END AS archetype,
  CASE
    WHEN (profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN attachment_style
    ELSE NULL::text
  END AS attachment_style,
  CASE
    WHEN (profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN love_languages
    ELSE '{}'::jsonb
  END AS love_languages,
  is_verified,
  created_at,
  '{}'::jsonb AS profile_field_sources,
  profile_type,
  is_official,
  is_premium
FROM public.profiles p
WHERE is_current_member_active()
  AND profile_type = 'real_user'
  AND age >= 18
  AND age <= 120
  AND (profile_field_sources ->> 'age') = 'USER PROVIDED'
  AND is_suspended IS FALSE
  AND is_incognito IS FALSE
  AND is_active_discoverable_auth_profile(id);

-- Update get_chat_partner_profiles_v1 to also return is_official.
DROP FUNCTION IF EXISTS public.get_chat_partner_profiles_v1(uuid[]);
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
  is_official boolean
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
    p.is_official
  FROM public.profiles p
  WHERE auth.uid() IS NOT NULL
    AND p.id = ANY(p_partner_ids)
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE (c.participant_a = auth.uid() AND c.participant_b = p.id)
         OR (c.participant_b = auth.uid() AND c.participant_a = p.id)
    );
$$;

REVOKE ALL ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) TO authenticated;

NOTIFY pgrst, 'reload schema';

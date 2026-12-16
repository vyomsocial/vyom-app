-- Server-authoritative discovery & search RPC for public.profiles.
-- Needed because discoverable_profiles_v2 has security_invoker=true while
-- public.profiles RLS restricts direct SELECT to auth.uid() = id.

CREATE OR REPLACE FUNCTION public.get_discoverable_profiles_v1(
  p_limit integer DEFAULT 20,
  p_offset integer DEFAULT 0,
  p_search text DEFAULT NULL
)
RETURNS TABLE (
  id uuid,
  first_name text,
  username text,
  age integer,
  gender text,
  bio text,
  profession text,
  company text,
  city text,
  avatar_urls text[],
  archetype text,
  attachment_style text,
  love_languages jsonb,
  is_verified boolean,
  created_at timestamptz,
  profile_field_sources jsonb,
  profile_type text,
  is_official boolean,
  is_premium boolean,
  tags text[]
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH params AS (
    SELECT
      LEAST(GREATEST(COALESCE(p_limit, 20), 1), 100) AS lim,
      GREATEST(COALESCE(p_offset, 0), 0) AS off,
      NULLIF(pg_catalog.btrim(regexp_replace(COALESCE(p_search, ''), '^@+', '')), '') AS q
  )
  SELECT
    p.id,
    CASE
      WHEN (p.profile_field_sources ->> 'first_name') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED'])
        THEN p.first_name
      ELSE NULL::text
    END AS first_name,
    p.username,
    CASE
      WHEN (p.profile_field_sources ->> 'age') = 'USER PROVIDED' THEN p.age
      ELSE NULL::integer
    END AS age,
    CASE
      WHEN (p.profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN p.gender
      ELSE NULL::text
    END AS gender,
    CASE
      WHEN (p.profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN p.bio
      ELSE NULL::text
    END AS bio,
    CASE
      WHEN (p.profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN p.profession
      ELSE NULL::text
    END AS profession,
    CASE
      WHEN (p.profile_field_sources ->> 'company') = 'USER PROVIDED' THEN p.company
      ELSE NULL::text
    END AS company,
    CASE
      WHEN (p.profile_field_sources ->> 'city') = 'USER PROVIDED' THEN p.city
      ELSE NULL::text
    END AS city,
    CASE
      WHEN (p.profile_field_sources ->> 'avatar_urls') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED'])
        THEN p.avatar_urls
      ELSE '{}'::text[]
    END AS avatar_urls,
    CASE
      WHEN (p.profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN p.archetype
      ELSE NULL::text
    END AS archetype,
    CASE
      WHEN (p.profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN p.attachment_style
      ELSE NULL::text
    END AS attachment_style,
    CASE
      WHEN (p.profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN p.love_languages
      ELSE '{}'::jsonb
    END AS love_languages,
    p.is_verified,
    p.created_at,
    '{}'::jsonb AS profile_field_sources,
    p.profile_type,
    p.is_official,
    p.is_premium,
    CASE
      WHEN private.vyom_interests_public_v1(p.id) THEN p.tags
      ELSE NULL::text[]
    END AS tags
  FROM public.profiles p
  CROSS JOIN params
  JOIN auth.users u ON u.id = p.id AND u.deleted_at IS NULL
  WHERE coalesce(auth.role(), '') = 'authenticated'
    AND p.id <> auth.uid()
    AND private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(p.id)
    AND public.is_current_member_active()
    AND COALESCE(p.profile_type, 'real_user') = 'real_user'
    AND p.age >= 18
    AND p.age <= 120
    AND (p.profile_field_sources ->> 'age') = 'USER PROVIDED'
    AND COALESCE(p.is_suspended, false) = false
    AND COALESCE(p.is_incognito, false) = false
    AND COALESCE(p.is_private, false) = false
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = auth.uid() AND c.target_user_id = p.id)
          OR (c.target_user_id = auth.uid() AND c.user_id = p.id)
        )
    )
    AND (
      params.q IS NULL
      OR p.first_name ILIKE '%' || params.q || '%'
      OR COALESCE(p.username, '') ILIKE '%' || params.q || '%'
      OR COALESCE(p.city, '') ILIKE '%' || params.q || '%'
      OR COALESCE(p.profession, '') ILIKE '%' || params.q || '%'
    )
  ORDER BY (p.barg_username IS NOT NULL) ASC, p.created_at DESC NULLS LAST, p.id DESC
  LIMIT (SELECT lim FROM params)
  OFFSET (SELECT off FROM params);
$$;

REVOKE ALL ON FUNCTION public.get_discoverable_profiles_v1(integer, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_discoverable_profiles_v1(integer, integer, text) TO authenticated;

NOTIFY pgrst, 'reload schema';

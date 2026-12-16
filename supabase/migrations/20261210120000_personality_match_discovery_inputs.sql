-- Provide only explicitly public match inputs to the authenticated discovery
-- feed. Raw private personality_profiles rows are never exposed to candidates.

CREATE OR REPLACE FUNCTION private.vyom_interests_public_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT COALESCE((
    SELECT pv.interests_visible IN ('everyone', 'visible')
    FROM public.profile_visibility pv
    WHERE pv.user_id = p_user_id
  ), true);
$$;

REVOKE ALL ON FUNCTION private.vyom_interests_public_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_interests_public_v1(uuid)
  TO authenticated;

CREATE OR REPLACE VIEW public.discoverable_profiles_v2 AS
SELECT
  id,
  CASE WHEN (profile_field_sources ->> 'first_name') = ANY
    (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN first_name ELSE NULL::text END AS first_name,
  CASE WHEN (profile_field_sources ->> 'age') = 'USER PROVIDED' THEN age ELSE NULL::integer END AS age,
  CASE WHEN (profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN gender ELSE NULL::text END AS gender,
  CASE WHEN (profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN bio ELSE NULL::text END AS bio,
  CASE WHEN (profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN profession ELSE NULL::text END AS profession,
  CASE WHEN (profile_field_sources ->> 'company') = 'USER PROVIDED' THEN company ELSE NULL::text END AS company,
  CASE WHEN (profile_field_sources ->> 'city') = 'USER PROVIDED' THEN city ELSE NULL::text END AS city,
  CASE WHEN (profile_field_sources ->> 'avatar_urls') = ANY
    (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN avatar_urls ELSE '{}'::text[] END AS avatar_urls,
  CASE WHEN (profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN archetype ELSE NULL::text END AS archetype,
  CASE WHEN (profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN attachment_style ELSE NULL::text END AS attachment_style,
  CASE WHEN (profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN love_languages ELSE '{}'::jsonb END AS love_languages,
  is_verified,
  created_at,
  '{}'::jsonb AS profile_field_sources,
  profile_type,
  is_official,
  is_premium,
  CASE
    WHEN private.vyom_interests_public_v1(p.id) THEN p.tags
    ELSE NULL
  END AS tags
FROM public.profiles p
WHERE private.vyom_current_user_is_adult_v1()
  AND private.vyom_user_is_adult_v1(p.id)
  AND is_current_member_active()
  AND profile_type = 'real_user'
  AND age BETWEEN 18 AND 120
  AND (profile_field_sources ->> 'age') = 'USER PROVIDED'
  AND is_suspended IS FALSE
  AND is_incognito IS FALSE
  AND is_active_discoverable_auth_profile(id)
  AND NOT EXISTS (
    SELECT 1 FROM public.explore_user_controls c
    WHERE c.control = 'block'
      AND (
        (c.user_id = (SELECT auth.uid()) AND c.target_user_id = p.id)
        OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = p.id)
      )
  );

ALTER VIEW public.discoverable_profiles_v2 SET (security_invoker = true);

CREATE OR REPLACE FUNCTION public.nearby_profiles_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(profile jsonb, distance_km double precision)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
      AND private.vyom_current_user_is_adult_v1()
      AND public.is_current_member_active()
  ), candidates AS (
    SELECT to_jsonb(p) AS profile_row,
      private.vyom_interests_public_v1(p.id) AS has_public_interests,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.profiles p
    JOIN public.vyom_user_locations l ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin o
    WHERE l.user_id <> (SELECT auth.uid())
      AND private.vyom_user_is_adult_v1(l.user_id)
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND coalesce(to_jsonb(p)->>'profile_type', 'real_user') = 'real_user'
      AND NOT EXISTS (
        SELECT 1 FROM public.profile_visibility hidden
        WHERE hidden.user_id = l.user_id
          AND (hidden.discoverability::text IN ('false', 'hidden', 'off', 'private', 'none') OR hidden.profile_visibility = 'private')
      )
      AND NOT EXISTS (
        SELECT 1 FROM public.explore_user_controls c
        WHERE c.control = 'block'
          AND ((c.user_id = (SELECT auth.uid()) AND c.target_user_id = l.user_id)
            OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = l.user_id))
      )
  )
  SELECT jsonb_strip_nulls(jsonb_build_object(
      'id', profile_row->'id', 'first_name', profile_row->'first_name',
      'full_name', profile_row->'full_name', 'barg_full_name', profile_row->'barg_full_name',
      'age', profile_row->'age', 'profession', profile_row->'profession',
      'archetype', CASE WHEN profile_row->'profile_field_sources'->>'archetype' = 'USER PROVIDED'
        THEN profile_row->'archetype' END,
      'attachment_style', CASE WHEN profile_row->'profile_field_sources'->>'attachment_style' = 'USER PROVIDED'
        THEN profile_row->'attachment_style' END,
      'love_languages', CASE WHEN profile_row->'profile_field_sources'->>'love_languages' = 'USER PROVIDED'
        THEN profile_row->'love_languages' END,
      'city', profile_row->'city', 'location', profile_row->'location', 'bio', profile_row->'bio',
      'avatar_url', profile_row->'avatar_url', 'avatar_urls', profile_row->'avatar_urls',
      'tags', CASE WHEN candidates.has_public_interests THEN profile_row->'tags' END,
      'is_verified', profile_row->'is_verified', 'is_official', profile_row->'is_official',
      'is_premium', profile_row->'is_premium', 'zodiac', profile_row->'zodiac'
    )), candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

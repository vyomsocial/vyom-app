-- Include is_official and is_premium in nearby_profiles_v1 so all nearby users see Official/Premium Gold profiles.
CREATE OR REPLACE FUNCTION public.nearby_profiles_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(profile jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
  ),
  candidates AS (
    SELECT
      to_jsonb(p) AS profile_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.profiles AS p
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE l.user_id <> (SELECT auth.uid())
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', profile_row->'id',
      'first_name', profile_row->'first_name',
      'full_name', profile_row->'full_name',
      'barg_full_name', profile_row->'barg_full_name',
      'age', profile_row->'age',
      'profession', profile_row->'profession',
      'archetype', profile_row->'archetype',
      'city', profile_row->'city',
      'location', profile_row->'location',
      'bio', profile_row->'bio',
      'avatar_url', profile_row->'avatar_url',
      'avatar_urls', profile_row->'avatar_urls',
      'tags', profile_row->'tags',
      'compatibility_score', profile_row->'compatibility_score',
      'is_verified', profile_row->'is_verified',
      'is_official', profile_row->'is_official',
      'is_premium', profile_row->'is_premium',
      'zodiac', profile_row->'zodiac'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$function$;

NOTIFY pgrst, 'reload schema';

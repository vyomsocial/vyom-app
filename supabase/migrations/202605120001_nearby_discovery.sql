CREATE TABLE IF NOT EXISTS public.vyom_user_locations (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  latitude double precision NOT NULL CHECK (latitude BETWEEN -90 AND 90),
  longitude double precision NOT NULL CHECK (longitude BETWEEN -180 AND 180),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.vyom_user_locations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.vyom_user_locations FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.vyom_user_locations TO authenticated;

DROP POLICY IF EXISTS vyom_user_locations_owner_access
  ON public.vyom_user_locations;
CREATE POLICY vyom_user_locations_owner_access
  ON public.vyom_user_locations
  FOR ALL
  TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.nearby_profiles_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(profile jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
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
      'zodiac', profile_row->'zodiac'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE FUNCTION public.nearby_community_posts_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(post jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
  ),
  candidates AS (
    SELECT
      to_jsonb(c) AS post_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.community_posts AS c
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(c)->>'user_id'
    JOIN public.profiles AS p
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE coalesce((to_jsonb(c)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(c)->>'visibility', 'public') = 'public'
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', post_row->'id',
      'user_id', post_row->'user_id',
      'author_name', post_row->'author_name',
      'author_avatar', post_row->'author_avatar',
      'circle_name', post_row->'circle_name',
      'title', post_row->'title',
      'content', post_row->'content',
      'media_url', post_row->'media_url',
      'tags', post_row->'tags',
      'likes_count', post_row->'likes_count',
      'comments_count', post_row->'comments_count',
      'created_at', post_row->'created_at'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE FUNCTION public.nearby_vyom_reels_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(reel jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
  ),
  candidates AS (
    SELECT
      to_jsonb(r) AS reel_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.vyom_reels AS r
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(r)->>'user_id'
    JOIN public.profiles AS p
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE coalesce((to_jsonb(r)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(r)->>'visibility', 'public') = 'public'
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', reel_row->'id',
      'user_id', reel_row->'user_id',
      'video_url', reel_row->'video_url',
      'thumbnail_url', reel_row->'thumbnail_url',
      'prompt', reel_row->'prompt',
      'audio_track', reel_row->'audio_track',
      'caption', reel_row->'caption',
      'created_at', reel_row->'created_at',
      'author_name', reel_row->'author_name'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

REVOKE ALL ON FUNCTION public.nearby_profiles_v1(double precision, integer)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.nearby_community_posts_v1(double precision, integer)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.nearby_vyom_reels_v1(double precision, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nearby_profiles_v1(double precision, integer)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.nearby_community_posts_v1(double precision, integer)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.nearby_vyom_reels_v1(double precision, integer)
  TO authenticated;

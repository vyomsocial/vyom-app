-- Top, Trending, and New Creators discovery RPC for VYOM Discover -> Creators
-- Unifies VYOM-native creators and legacy BARG creators while excluding blocked/underage accounts.

CREATE OR REPLACE FUNCTION public.fetch_top_creators_v1(
  p_category text DEFAULT 'top',
  p_limit integer DEFAULT 30
)
RETURNS TABLE (
  id uuid,
  full_name text,
  username text,
  avatar_url text,
  profession text,
  location text,
  bio text,
  is_verified boolean,
  is_official boolean,
  is_premium boolean,
  followers_count integer,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_limit integer := LEAST(60, GREATEST(1, COALESCE(p_limit, 30)));
  v_cat text := lower(btrim(COALESCE(p_category, 'top')));
BEGIN
  RETURN QUERY
  SELECT
    p.id,
    COALESCE(NULLIF(btrim(p.full_name), ''), NULLIF(btrim(p.barg_full_name), ''), NULLIF(btrim(p.first_name), ''), 'VYOM Creator') AS full_name,
    COALESCE(NULLIF(btrim(p.username), ''), NULLIF(btrim(p.barg_username), '')) AS username,
    COALESCE(NULLIF(btrim(p.avatar_url), ''), '') AS avatar_url,
    COALESCE(NULLIF(btrim(p.profession), ''), NULLIF(btrim(p.barg_business_category_name), ''), 'Creator') AS profession,
    COALESCE(NULLIF(btrim(p.city), ''), NULLIF(btrim(p.location), ''), '') AS location,
    COALESCE(NULLIF(btrim(p.bio), ''), NULLIF(btrim(p.barg_biography), ''), '') AS bio,
    COALESCE(p.is_verified, false) OR COALESCE(p.barg_is_verified, false) AS is_verified,
    COALESCE(p.is_official, false) AS is_official,
    COALESCE(p.is_premium, false) AS is_premium,
    GREATEST(
      COALESCE(p.barg_followers_count, 0),
      COALESCE((
        SELECT count(*)::integer
        FROM public.user_follows uf
        WHERE uf.target_id = p.id::text
           OR (p.barg_user_id IS NOT NULL AND uf.target_id = 'barg_' || p.barg_user_id)
      ), 0)
    ) AS followers_count,
    p.created_at
  FROM public.profiles p
  WHERE COALESCE(p.is_suspended, false) = false
    AND (v_uid IS NULL OR p.id <> v_uid)
    AND (
      v_uid IS NULL
      OR NOT EXISTS (
        SELECT 1 FROM public.user_blocks b
        WHERE (b.blocker_id = v_uid AND b.blocked_id = p.id)
           OR (b.blocker_id = p.id AND b.blocked_id = v_uid)
      )
    )
    AND (
      COALESCE(p.is_verified, false) = true
      OR COALESCE(p.is_official, false) = true
      OR NULLIF(btrim(COALESCE(p.barg_username, p.username, '')), '') IS NOT NULL
      OR lower(COALESCE(p.profession, '')) LIKE '%creator%'
      OR lower(COALESCE(p.profession, '')) LIKE '%artist%'
      OR lower(COALESCE(p.profession, '')) LIKE '%designer%'
    )
  ORDER BY
    CASE WHEN v_cat = 'new' THEN 0 ELSE 1 END DESC,
    CASE WHEN v_cat = 'new' THEN p.created_at END DESC NULLS LAST,
    CASE WHEN v_cat = 'trending' THEN COALESCE(p.last_active_at, p.updated_at, p.created_at) END DESC NULLS LAST,
    COALESCE(p.is_official, false) DESC,
    (COALESCE(p.is_verified, false) OR COALESCE(p.barg_is_verified, false)) DESC,
    followers_count DESC,
    p.created_at DESC NULLS LAST
  LIMIT v_limit;
END;
$$;

REVOKE ALL ON FUNCTION public.fetch_top_creators_v1(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fetch_top_creators_v1(text, integer) TO authenticated;

NOTIFY pgrst, 'reload schema';

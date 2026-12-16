-- Unify legacy BARG profiles into canonical public.profiles without deleting
-- barg_profiles or breaking existing UUIDs and social relationships.

BEGIN;

ALTER TABLE public.profiles DISABLE TRIGGER vyom_public_profile_age_guard_v1;

-- 1. Backfill missing fields on existing public.profiles rows that match a
--    barg_profiles record by id or lower-cased barg_username.
UPDATE public.profiles p
SET
  first_name = COALESCE(
    NULLIF(pg_catalog.btrim(p.first_name), ''),
    NULLIF(pg_catalog.btrim(b.first_name), ''),
    NULLIF(pg_catalog.btrim(b.barg_full_name), ''),
    b.barg_username
  ),
  full_name = COALESCE(
    NULLIF(pg_catalog.btrim(p.full_name), ''),
    NULLIF(pg_catalog.btrim(b.full_name), ''),
    NULLIF(pg_catalog.btrim(b.barg_full_name), ''),
    b.barg_username
  ),
  bio = COALESCE(
    NULLIF(pg_catalog.btrim(p.bio), ''),
    NULLIF(pg_catalog.btrim(b.barg_biography), ''),
    p.bio
  ),
  avatar_url = COALESCE(
    NULLIF(pg_catalog.btrim(p.avatar_url), ''),
    NULLIF(pg_catalog.btrim(b.avatar_url), '')
  ),
  avatar_urls = CASE
    WHEN COALESCE(pg_catalog.array_length(p.avatar_urls, 1), 0) > 0
      THEN p.avatar_urls
    WHEN COALESCE(pg_catalog.array_length(b.avatar_urls, 1), 0) > 0
      THEN b.avatar_urls
    WHEN NULLIF(pg_catalog.btrim(b.avatar_url), '') IS NOT NULL
      THEN ARRAY[b.avatar_url]
    ELSE COALESCE(p.avatar_urls, '{}'::text[])
  END,
  is_verified = COALESCE(p.is_verified, false) OR COALESCE(b.barg_is_verified, false),
  profile_type = COALESCE(NULLIF(pg_catalog.btrim(p.profile_type), ''), 'real_user'),
  barg_user_id = COALESCE(NULLIF(pg_catalog.btrim(p.barg_user_id), ''), b.barg_user_id),
  barg_username = COALESCE(NULLIF(pg_catalog.btrim(p.barg_username), ''), b.barg_username),
  barg_full_name = COALESCE(NULLIF(pg_catalog.btrim(p.barg_full_name), ''), b.barg_full_name),
  barg_biography = COALESCE(NULLIF(pg_catalog.btrim(p.barg_biography), ''), b.barg_biography),
  barg_followers_count = COALESCE(p.barg_followers_count, b.barg_followers_count),
  barg_follows_count = COALESCE(p.barg_follows_count, b.barg_follows_count),
  barg_posts_count = COALESCE(p.barg_posts_count, b.barg_posts_count)
FROM public.barg_profiles b
WHERE (
  p.id = b.barg_id
  OR (
    NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
    AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
        pg_catalog.lower(pg_catalog.btrim(b.barg_username))
  )
);

-- 2. Insert any remaining barg_profiles that do not yet have a public.profiles row.
INSERT INTO public.profiles (
  id,
  first_name,
  full_name,
  bio,
  avatar_url,
  avatar_urls,
  is_verified,
  is_suspended,
  is_incognito,
  is_private,
  profile_type,
  barg_user_id,
  barg_username,
  barg_full_name,
  barg_biography,
  barg_followers_count,
  barg_follows_count,
  barg_posts_count,
  created_at,
  updated_at
)
SELECT
  b.barg_id,
  COALESCE(
    NULLIF(pg_catalog.btrim(b.first_name), ''),
    NULLIF(pg_catalog.btrim(b.barg_full_name), ''),
    b.barg_username,
    'VYOM Member'
  ),
  COALESCE(
    NULLIF(pg_catalog.btrim(b.full_name), ''),
    NULLIF(pg_catalog.btrim(b.barg_full_name), ''),
    b.barg_username,
    'VYOM Member'
  ),
  COALESCE(b.barg_biography, ''),
  b.avatar_url,
  CASE
    WHEN COALESCE(pg_catalog.array_length(b.avatar_urls, 1), 0) > 0
      THEN b.avatar_urls
    WHEN NULLIF(pg_catalog.btrim(b.avatar_url), '') IS NOT NULL
      THEN ARRAY[b.avatar_url]
    ELSE '{}'::text[]
  END,
  COALESCE(b.barg_is_verified, false),
  false,
  false,
  false,
  'real_user',
  b.barg_user_id,
  b.barg_username,
  b.barg_full_name,
  b.barg_biography,
  b.barg_followers_count,
  b.barg_follows_count,
  b.barg_posts_count,
  COALESCE(b.barg_created_at, pg_catalog.now()),
  COALESCE(b.barg_updated_at, pg_catalog.now())
FROM public.barg_profiles b
WHERE NOT EXISTS (
  SELECT 1
  FROM public.profiles p
  WHERE p.id = b.barg_id
     OR (
       NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
       AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
           pg_catalog.lower(pg_catalog.btrim(b.barg_username))
     )
)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.profiles ENABLE TRIGGER vyom_public_profile_age_guard_v1;

COMMIT;

-- 3. Normalize legacy 'barg_<id>' follow rows in public.user_follows to
--    canonical public.profiles.id UUIDs while preserving timestamps and avoiding
--    duplicate rows.
WITH resolved_legacy_follows AS (
  SELECT
    uf.follower_id,
    uf.target_id AS legacy_target_id,
    uf.created_at,
    p.id::text AS canonical_target_id
  FROM public.user_follows uf
  JOIN public.barg_profiles b
    ON uf.target_id = ('barg_' || b.barg_id::text)
    OR (
      NULLIF(pg_catalog.btrim(b.barg_user_id), '') IS NOT NULL
      AND uf.target_id = ('barg_' || b.barg_user_id)
    )
  JOIN public.profiles p
    ON p.id = b.barg_id
    OR (
      NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
      AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
          pg_catalog.lower(pg_catalog.btrim(b.barg_username))
    )
  WHERE uf.target_id LIKE 'barg\_%' ESCAPE '\'
    AND uf.follower_id <> p.id
),
inserted AS (
  INSERT INTO public.user_follows (follower_id, target_id, created_at)
  SELECT follower_id, canonical_target_id, created_at
  FROM resolved_legacy_follows
  ON CONFLICT (follower_id, target_id) DO NOTHING
  RETURNING follower_id
)
DELETE FROM public.user_follows uf
USING resolved_legacy_follows r
WHERE uf.follower_id = r.follower_id
  AND uf.target_id = r.legacy_target_id;

-- 4. Update get_follow_stats_v1 so all VYOM users (including BARG-origin users)
--    have accurate follower and following counts.
CREATE OR REPLACE FUNCTION public.get_follow_stats_v1(p_target_id text)
RETURNS TABLE(followers bigint, following bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    (
      SELECT pg_catalog.count(*)
      FROM public.user_follows uf
      WHERE uf.target_id = p_target_id
    ) AS followers,
    (
      SELECT pg_catalog.count(*)
      FROM public.user_follows uf
      WHERE uf.follower_id::text = p_target_id
    ) AS following
  WHERE auth.uid() IS NOT NULL
    AND nullif(pg_catalog.btrim(p_target_id), '') IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_follow_stats_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_stats_v1(text) TO authenticated;

-- 5. Provide a secure, block-aware and privacy-aware RPC to fetch follower or
--    following profile lists for any VYOM user (including BARG-origin users).
CREATE OR REPLACE FUNCTION public.get_follow_profiles_v1(
  p_target_id uuid,
  p_kind text DEFAULT 'followers'
)
RETURNS TABLE(
  id uuid,
  first_name text,
  full_name text,
  bio text,
  profession text,
  city text,
  location text,
  avatar_url text,
  avatar_urls text[],
  is_verified boolean,
  is_official boolean,
  is_premium boolean,
  barg_username text,
  barg_full_name text,
  barg_biography text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_is_private boolean := false;
  v_is_connected boolean := false;
BEGIN
  IF v_viewer_id IS NULL OR p_target_id IS NULL THEN
    RETURN;
  END IF;

  IF p_target_id <> v_viewer_id AND EXISTS (
    SELECT 1
    FROM public.explore_user_controls c
    WHERE c.control = 'block'
      AND (
        (c.user_id = v_viewer_id AND c.target_user_id = p_target_id)
        OR (c.user_id = p_target_id AND c.target_user_id = v_viewer_id)
      )
  ) THEN
    RETURN;
  END IF;

  SELECT
    COALESCE(p.is_private, false)
      OR COALESCE(pv.profile_visibility = 'private', false)
  INTO v_is_private
  FROM public.profiles p
  LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
  WHERE p.id = p_target_id
    AND COALESCE(p.is_suspended, false) = false;

  IF NOT FOUND THEN
    RETURN;
  END IF;

  v_is_connected := (p_target_id = v_viewer_id) OR EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_viewer_id AND fr.recipient_id = p_target_id)
        OR (fr.requester_id = p_target_id AND fr.recipient_id = v_viewer_id)
      )
  );

  IF v_is_private AND NOT v_is_connected THEN
    RETURN;
  END IF;

  IF pg_catalog.lower(COALESCE(p_kind, 'followers')) = 'following' THEN
    RETURN QUERY
    SELECT
      p.id,
      p.first_name,
      p.full_name,
      p.bio,
      p.profession,
      p.city,
      p.location,
      p.avatar_url,
      p.avatar_urls,
      COALESCE(p.is_verified, false),
      COALESCE(p.is_official, false),
      COALESCE(p.is_premium, false),
      p.barg_username,
      p.barg_full_name,
      p.barg_biography
    FROM public.user_follows uf
    JOIN public.profiles p ON p.id::text = uf.target_id
    WHERE uf.follower_id = p_target_id
      AND COALESCE(p.is_suspended, false) = false
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls c
        WHERE c.control = 'block'
          AND (
            (c.user_id = v_viewer_id AND c.target_user_id = p.id)
            OR (c.user_id = p.id AND c.target_user_id = v_viewer_id)
          )
      )
    ORDER BY uf.created_at DESC;
  ELSE
    RETURN QUERY
    SELECT
      p.id,
      p.first_name,
      p.full_name,
      p.bio,
      p.profession,
      p.city,
      p.location,
      p.avatar_url,
      p.avatar_urls,
      COALESCE(p.is_verified, false),
      COALESCE(p.is_official, false),
      COALESCE(p.is_premium, false),
      p.barg_username,
      p.barg_full_name,
      p.barg_biography
    FROM public.user_follows uf
    JOIN public.profiles p ON p.id = uf.follower_id
    WHERE uf.target_id = p_target_id::text
      AND COALESCE(p.is_suspended, false) = false
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls c
        WHERE c.control = 'block'
          AND (
            (c.user_id = v_viewer_id AND c.target_user_id = p.id)
            OR (c.user_id = p.id AND c.target_user_id = v_viewer_id)
          )
      )
    ORDER BY uf.created_at DESC;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.get_follow_profiles_v1(uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_profiles_v1(uuid, text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

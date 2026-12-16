-- Sync BARG profile pictures & follower/following counts into public.profiles
-- and update get_follow_stats_v1 to include BARG counts seamlessly.

BEGIN;

-- 1. Backfill missing avatar_url, avatar_urls, barg_followers_count, and
--    barg_follows_count on public.profiles from public.barg_profiles.
DO $$
DECLARE
  v_has_pic_col boolean;
  v_has_followers_col boolean;
  v_has_follows_col boolean;
  v_has_following_col boolean;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'barg_profiles'
      AND column_name = 'barg_profile_pic_url'
  ) INTO v_has_pic_col;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'barg_profiles'
      AND column_name = 'barg_followers_count'
  ) INTO v_has_followers_col;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'barg_profiles'
      AND column_name = 'barg_follows_count'
  ) INTO v_has_follows_col;

  SELECT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'barg_profiles'
      AND column_name = 'barg_following_count'
  ) INTO v_has_following_col;

  IF v_has_pic_col THEN
    UPDATE public.profiles p
    SET
      avatar_url = COALESCE(
        NULLIF(pg_catalog.btrim(p.avatar_url), ''),
        NULLIF(pg_catalog.btrim(b.barg_profile_pic_url), '')
      ),
      avatar_urls = CASE
        WHEN pg_catalog.cardinality(COALESCE(p.avatar_urls, ARRAY[]::text[])) > 0
          THEN p.avatar_urls
        WHEN NULLIF(pg_catalog.btrim(b.barg_profile_pic_url), '') IS NOT NULL
          THEN ARRAY[pg_catalog.btrim(b.barg_profile_pic_url)]
        ELSE p.avatar_urls
      END
    FROM public.barg_profiles b
    WHERE (
      p.id = b.barg_id
      OR (
        NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
        AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
            pg_catalog.lower(pg_catalog.btrim(b.barg_username))
      )
    )
    AND NULLIF(pg_catalog.btrim(b.barg_profile_pic_url), '') IS NOT NULL;
  END IF;

  IF v_has_followers_col THEN
    UPDATE public.profiles p
    SET barg_followers_count = GREATEST(
      COALESCE(p.barg_followers_count, 0),
      COALESCE(b.barg_followers_count, 0)
    )
    FROM public.barg_profiles b
    WHERE (
      p.id = b.barg_id
      OR (
        NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
        AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
            pg_catalog.lower(pg_catalog.btrim(b.barg_username))
      )
    )
    AND b.barg_followers_count IS NOT NULL;
  END IF;

  IF v_has_follows_col THEN
    UPDATE public.profiles p
    SET barg_follows_count = GREATEST(
      COALESCE(p.barg_follows_count, 0),
      COALESCE(b.barg_follows_count, 0)
    )
    FROM public.barg_profiles b
    WHERE (
      p.id = b.barg_id
      OR (
        NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
        AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
            pg_catalog.lower(pg_catalog.btrim(b.barg_username))
      )
    )
    AND b.barg_follows_count IS NOT NULL;
  ELSIF v_has_following_col THEN
    UPDATE public.profiles p
    SET barg_follows_count = GREATEST(
      COALESCE(p.barg_follows_count, 0),
      COALESCE(b.barg_following_count, 0)
    )
    FROM public.barg_profiles b
    WHERE (
      p.id = b.barg_id
      OR (
        NULLIF(pg_catalog.btrim(b.barg_username), '') IS NOT NULL
        AND pg_catalog.lower(pg_catalog.btrim(p.barg_username)) =
            pg_catalog.lower(pg_catalog.btrim(b.barg_username))
      )
    )
    AND b.barg_following_count IS NOT NULL;
  END IF;
END $$;

-- 2. Update get_follow_stats_v1 so BARG-origin users always return accurate
--    followers and following counts (combining user_follows & barg counts).
CREATE OR REPLACE FUNCTION public.get_follow_stats_v1(p_target_id text)
RETURNS TABLE(followers bigint, following bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH target_profile AS (
    SELECT
      COALESCE(p.barg_followers_count, 0)::bigint AS barg_followers,
      COALESCE(p.barg_follows_count, 0)::bigint AS barg_following
    FROM public.profiles p
    WHERE p.id::text = p_target_id
       OR (p.barg_user_id IS NOT NULL AND ('barg_' || p.barg_user_id) = p_target_id)
    LIMIT 1
  )
  SELECT
    GREATEST(
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.target_id = p_target_id
      ),
      COALESCE((SELECT tp.barg_followers FROM target_profile tp), 0)
    ) AS followers,
    GREATEST(
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.follower_id::text = p_target_id
      ),
      COALESCE((SELECT tp.barg_following FROM target_profile tp), 0)
    ) AS following
  WHERE auth.uid() IS NOT NULL
    AND nullif(pg_catalog.btrim(p_target_id), '') IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_follow_stats_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_stats_v1(text) TO authenticated;

COMMIT;

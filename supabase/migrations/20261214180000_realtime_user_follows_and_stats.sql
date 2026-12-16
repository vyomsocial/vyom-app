-- Enable Supabase Realtime on public.user_follows so follower/following counts
-- update live across all profile screens when any user follows or unfollows.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'user_follows'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.user_follows;
  END IF;
END;
$$;

-- Ensure get_follow_stats_v1 always returns a row when p_target_id is non-empty.
CREATE OR REPLACE FUNCTION public.get_follow_stats_v1(p_target_id text)
RETURNS TABLE(followers bigint, following bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    (
      SELECT pg_catalog.count(*)::bigint
      FROM public.user_follows uf
      WHERE uf.target_id::text = p_target_id
    ) AS followers,
    (
      SELECT pg_catalog.count(*)::bigint
      FROM public.user_follows uf
      WHERE uf.follower_id::text = p_target_id
    ) AS following
  WHERE nullif(pg_catalog.btrim(p_target_id), '') IS NOT NULL;
$$;

GRANT EXECUTE ON FUNCTION public.get_follow_stats_v1(text) TO authenticated;

NOTIFY pgrst, 'reload schema';

CREATE INDEX IF NOT EXISTS user_follows_target_id_idx
  ON public.user_follows (target_id);

CREATE INDEX IF NOT EXISTS user_follows_follower_id_text_idx
  ON public.user_follows ((follower_id::text));

CREATE OR REPLACE FUNCTION public.get_follow_stats_v1(p_target_id text)
RETURNS TABLE(followers bigint, following bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    (
      SELECT count(*)
      FROM public.user_follows
      WHERE target_id = p_target_id
    ) AS followers,
    (
      SELECT count(*)
      FROM public.user_follows
      WHERE follower_id::text = p_target_id
    ) AS following
  WHERE auth.uid() IS NOT NULL
    AND nullif(btrim(p_target_id), '') IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_follow_stats_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_stats_v1(text) TO authenticated;

DO $$
BEGIN
  ALTER TABLE public.user_follows
    ADD CONSTRAINT user_follows_target_must_be_vyom_user_uuid_v1
    CHECK (
      target_id ~*
      '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    ) NOT VALID;
EXCEPTION
  WHEN duplicate_object THEN NULL;
END;
$$;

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
        AND target_id ~*
          '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    ) AS following
  WHERE auth.uid() IS NOT NULL
    AND nullif(btrim(p_target_id), '') IS NOT NULL;
$$;

REVOKE ALL ON FUNCTION public.get_follow_stats_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_follow_stats_v1(text) TO authenticated;

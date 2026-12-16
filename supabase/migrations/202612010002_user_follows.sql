CREATE TABLE IF NOT EXISTS public.user_follows (
  follower_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_id text NOT NULL CHECK (char_length(btrim(target_id)) > 0),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT user_follows_follower_target_key PRIMARY KEY (follower_id, target_id),
  CONSTRAINT user_follows_no_self_follow CHECK (target_id <> follower_id::text)
);

ALTER TABLE public.user_follows ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.user_follows TO authenticated;

DROP POLICY IF EXISTS user_follows_authenticated_read
  ON public.user_follows;
CREATE POLICY user_follows_authenticated_read
  ON public.user_follows
  FOR SELECT
  TO authenticated
  USING (true);

DROP POLICY IF EXISTS user_follows_insert_own
  ON public.user_follows;
CREATE POLICY user_follows_insert_own
  ON public.user_follows
  FOR INSERT
  TO authenticated
  WITH CHECK (
    follower_id = (SELECT auth.uid())
    AND target_id <> (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS user_follows_update_own
  ON public.user_follows;
CREATE POLICY user_follows_update_own
  ON public.user_follows
  FOR UPDATE
  TO authenticated
  USING (follower_id = (SELECT auth.uid()))
  WITH CHECK (
    follower_id = (SELECT auth.uid())
    AND target_id <> (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS user_follows_delete_own
  ON public.user_follows;
CREATE POLICY user_follows_delete_own
  ON public.user_follows
  FOR DELETE
  TO authenticated
  USING (follower_id = (SELECT auth.uid()));

CREATE UNIQUE INDEX IF NOT EXISTS user_follows_follower_target_key
  ON public.user_follows (follower_id, target_id);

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

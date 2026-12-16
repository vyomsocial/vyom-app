-- Tighten public.user_follows SELECT RLS so users can only read follow rows
-- where they are the follower or the target; aggregate counts for any user
-- continue to use the SECURITY DEFINER RPC public.get_follow_stats_v1(text).

DROP POLICY IF EXISTS user_follows_authenticated_read
  ON public.user_follows;
DROP POLICY IF EXISTS user_follows_read_own_relations
  ON public.user_follows;

CREATE POLICY user_follows_read_own_relations
  ON public.user_follows
  FOR SELECT
  TO authenticated
  USING (
    follower_id = (SELECT auth.uid())
    OR target_id = (SELECT auth.uid())::text
  );

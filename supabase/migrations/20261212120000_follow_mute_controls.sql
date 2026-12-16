DROP POLICY IF EXISTS user_follows_insert_own
  ON public.user_follows;
CREATE POLICY user_follows_insert_own
  ON public.user_follows
  FOR INSERT TO authenticated
  WITH CHECK (
    follower_id = (SELECT auth.uid())
    AND target_id <> (SELECT auth.uid())::text
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = (SELECT auth.uid()) AND c.target_user_id::text = target_id)
          OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id::text = target_id)
        )
    )
    AND EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id::text = target_id
        AND COALESCE(p.is_suspended, false) = false
        AND (
          (
            COALESCE(p.is_private, false) = false
            AND NOT EXISTS (
              SELECT 1
              FROM public.profile_visibility pv
              WHERE pv.user_id = p.id
                AND pv.profile_visibility = 'private'
            )
          )
          OR EXISTS (
            SELECT 1
            FROM public.friend_requests fr
            WHERE fr.status = 'accepted'
              AND (
                (fr.requester_id = (SELECT auth.uid()) AND fr.recipient_id = p.id)
                OR (fr.recipient_id = (SELECT auth.uid()) AND fr.requester_id = p.id)
              )
          )
        )
    )
  );

CREATE OR REPLACE FUNCTION public.fetch_muted_profiles_v1()
RETURNS TABLE (
  id uuid,
  first_name text,
  full_name text
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p.id, p.first_name, p.full_name
  FROM public.explore_user_controls c
  JOIN public.profiles p ON p.id = c.target_user_id
  WHERE c.user_id = auth.uid()
    AND c.control = 'mute'
  ORDER BY COALESCE(
    NULLIF(pg_catalog.btrim(p.first_name), ''),
    NULLIF(pg_catalog.btrim(p.full_name), ''),
    p.id::text
  );
$$;

REVOKE ALL ON FUNCTION public.fetch_muted_profiles_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fetch_muted_profiles_v1()
  TO authenticated;

NOTIFY pgrst, 'reload schema';

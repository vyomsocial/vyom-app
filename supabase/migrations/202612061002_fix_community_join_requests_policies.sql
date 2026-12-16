-- SQL-01: Align community_join_requests RLS with the existing status CHECK constraint
-- ('pending', 'accepted', 'rejected'). Applicant cancellation via status = 'cancelled'
-- is not part of the table schema or Flutter client logic, so remove the unused
-- applicant UPDATE policy and keep updates restricted to active circle admins/moderators.

DROP POLICY IF EXISTS community_join_requests_applicant_cancel
  ON public.community_join_requests;

DROP POLICY IF EXISTS community_join_requests_admin_update
  ON public.community_join_requests;
CREATE POLICY community_join_requests_admin_update
  ON public.community_join_requests
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_join_requests.community_id
        AND cm.user_id = (SELECT auth.uid())
        AND cm.status = 'active'
        AND cm.role IN ('admin', 'owner', 'moderator')
    )
    AND status IN ('pending', 'accepted', 'rejected')
  );

NOTIFY pgrst, 'reload schema';

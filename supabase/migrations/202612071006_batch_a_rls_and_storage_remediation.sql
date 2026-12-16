-- Batch A Remediation: Storage photos DELETE policy, community_messages active membership,
-- stories privacy/suspension/incognito filtering, and chat-media block enforcement.
-- Findings covered: P1-09, RLS-02, RLS-03, RLS-04

BEGIN;

-- 1. P1-09: Add permissive owner DELETE policy for `photos` bucket while preserving
-- the existing restrictive safety guard `vyom_photos_media_delete_guard_v1`.
DROP POLICY IF EXISTS vyom_photos_media_delete_v1 ON storage.objects;
CREATE POLICY vyom_photos_media_delete_v1
  ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'photos'
    AND auth.uid() IS NOT NULL
    AND (
      pg_catalog.split_part(name, '/', 1) = auth.uid()::text
      OR (
        pg_catalog.split_part(name, '/', 1) = 'reels'
        AND pg_catalog.split_part(name, '/', 2) = auth.uid()::text
      )
    )
  );

-- 2. RLS-02: Require active community membership (`cm.status = 'active'`) for reading
-- and sending community group chat messages.
DROP POLICY IF EXISTS community_messages_select_member ON public.community_messages;
CREATE POLICY community_messages_select_member
  ON public.community_messages
  FOR SELECT TO authenticated
  USING (
    public.is_current_member_active()
    AND EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_messages.community_id
        AND cm.user_id = auth.uid()
        AND cm.status = 'active'
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND (
          (e.user_id = auth.uid() AND e.target_user_id = community_messages.user_id)
          OR (e.target_user_id = auth.uid() AND e.user_id = community_messages.user_id)
        )
    )
  );

DROP POLICY IF EXISTS community_messages_insert_member ON public.community_messages;
CREATE POLICY community_messages_insert_member
  ON public.community_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_current_member_active()
    AND user_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_messages.community_id
        AND cm.user_id = auth.uid()
        AND cm.status = 'active'
    )
  );

-- 3. RLS-03: Enforce profile privacy, suspension, and incognito rules on `stories_select_active`.
DROP POLICY IF EXISTS stories_select_active ON public.stories;
CREATE POLICY stories_select_active
  ON public.stories
  FOR SELECT TO authenticated
  USING (
    public.is_current_member_active()
    AND expires_at > pg_catalog.now()
    AND EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id = stories.user_id
        AND COALESCE(p.is_suspended, false) = false
        AND (
          stories.user_id = auth.uid()
          OR (
            COALESCE(p.is_incognito, false) = false
            AND (
              COALESCE(p.is_private, false) = false
              OR EXISTS (
                SELECT 1
                FROM public.user_follows uf
                WHERE uf.follower_id = auth.uid()
                  AND uf.target_id::text = stories.user_id::text
              )
            )
          )
        )
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND (
          (e.user_id = auth.uid() AND e.target_user_id = stories.user_id)
          OR (e.target_user_id = auth.uid() AND e.user_id = stories.user_id)
        )
    )
  );

-- 4. RLS-04: Enforce block check (`vyom_can_message_user_v1`) on `chat-media` storage SELECT.
DROP POLICY IF EXISTS vyom_chat_media_select_v1 ON storage.objects;
CREATE POLICY vyom_chat_media_select_v1
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'chat-media'
    AND public.is_current_member_active()
    AND (storage.foldername(name))[1] = 'chat'
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id::text = (storage.foldername(name))[2]
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
        AND public.vyom_can_message_user_v1(
          CASE
            WHEN c.participant_a = auth.uid() THEN c.participant_b
            ELSE c.participant_a
          END
        )
    )
  );

COMMIT;

NOTIFY pgrst, 'reload schema';

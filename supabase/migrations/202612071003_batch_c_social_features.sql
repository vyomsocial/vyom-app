-- Batch C: Stories, Community Realtime Group Chat, and Chat Media Storage
-- Feature gaps covered: Stories creation/24h expiry/deletion, Community group chat,
-- and Chat camera/photo/video/audio/document attachment storage.

-- 1. Stories table with 24-hour expiry and strict RLS
CREATE TABLE IF NOT EXISTS public.stories (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  media_url text NOT NULL CHECK (length(btrim(media_url)) BETWEEN 1 AND 2048),
  media_type text NOT NULL DEFAULT 'image' CHECK (media_type IN ('image', 'video')),
  caption text NOT NULL DEFAULT '' CHECK (length(caption) <= 500),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  expires_at timestamptz NOT NULL DEFAULT (pg_catalog.now() + interval '24 hours')
);

CREATE INDEX IF NOT EXISTS stories_expires_created_idx
  ON public.stories (expires_at DESC, created_at DESC);
CREATE INDEX IF NOT EXISTS stories_user_expires_idx
  ON public.stories (user_id, expires_at DESC);

ALTER TABLE public.stories ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.stories FROM PUBLIC, anon;
GRANT SELECT, INSERT, DELETE ON TABLE public.stories TO authenticated;

DROP POLICY IF EXISTS stories_select_active ON public.stories;
CREATE POLICY stories_select_active
  ON public.stories
  FOR SELECT TO authenticated
  USING (
    public.is_current_member_active()
    AND expires_at > pg_catalog.now()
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

DROP POLICY IF EXISTS stories_insert_own ON public.stories;
CREATE POLICY stories_insert_own
  ON public.stories
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_current_member_active()
    AND user_id = auth.uid()
  );

DROP POLICY IF EXISTS stories_delete_own ON public.stories;
CREATE POLICY stories_delete_own
  ON public.stories
  FOR DELETE TO authenticated
  USING (user_id = auth.uid());

-- 2. Community Realtime Group Chat table & membership-scoped RLS
CREATE TABLE IF NOT EXISTS public.community_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  community_id uuid NOT NULL REFERENCES public.communities(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  sender_name text NOT NULL DEFAULT 'VYOM Member' CHECK (length(btrim(sender_name)) BETWEEN 1 AND 120),
  content text NOT NULL CHECK (length(btrim(content)) BETWEEN 1 AND 2000),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS community_messages_comm_created_idx
  ON public.community_messages (community_id, created_at ASC);

ALTER TABLE public.community_messages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.community_messages FROM PUBLIC, anon;
GRANT SELECT, INSERT, DELETE ON TABLE public.community_messages TO authenticated;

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
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND (
        (e.user_id = auth.uid() AND e.target_user_id = community_messages.sender_id)
        OR (e.target_user_id = auth.uid() AND e.user_id = community_messages.sender_id)
        )
    )
  );

DROP POLICY IF EXISTS community_messages_insert_member ON public.community_messages;
CREATE POLICY community_messages_insert_member
  ON public.community_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_current_member_active()
    AND sender_id = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.community_members cm
      WHERE cm.community_id = community_messages.community_id
        AND cm.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS community_messages_delete_own ON public.community_messages;
CREATE POLICY community_messages_delete_own
  ON public.community_messages
  FOR DELETE TO authenticated
  USING (sender_id = auth.uid());

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.community_messages;
EXCEPTION
  WHEN duplicate_object OR undefined_object THEN
    NULL;
END;
$$;

-- 3. Private chat-media bucket for chat photo/video/audio/document attachments
INSERT INTO storage.buckets (
  id, name, public, file_size_limit, allowed_mime_types
)
VALUES (
  'chat-media',
  'chat-media',
  false,
  26214400,
  ARRAY[
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'video/quicktime',
    'audio/mp4',
    'audio/aac',
    'audio/mpeg',
    'application/pdf'
  ]::text[]
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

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
      WHERE c.id = (storage.foldername(name))[2]
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

DROP POLICY IF EXISTS vyom_chat_media_insert_v1 ON storage.objects;
CREATE POLICY vyom_chat_media_insert_v1
  ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'chat-media'
    AND public.is_current_member_active()
    AND (storage.foldername(name))[1] = 'chat'
    AND (storage.foldername(name))[3] = auth.uid()::text
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = (storage.foldername(name))[2]
        AND (c.participant_a = auth.uid() OR c.participant_b = auth.uid())
    )
  );

DROP POLICY IF EXISTS vyom_chat_media_delete_v1 ON storage.objects;
CREATE POLICY vyom_chat_media_delete_v1
  ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'chat-media'
    AND (storage.foldername(name))[1] = 'chat'
    AND (storage.foldername(name))[3] = auth.uid()::text
  );

NOTIFY pgrst, 'reload schema';

-- Profile Highlights & Granular Profile Privacy Controls

ALTER TABLE public.profile_visibility
  ADD COLUMN IF NOT EXISTS bio_visible boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS location_visible boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS education_visible boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS profession_visible boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS languages_visible boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS follow_lists_visible text NOT NULL DEFAULT 'everyone',
  ADD COLUMN IF NOT EXISTS highlights_visible text NOT NULL DEFAULT 'everyone',
  ADD COLUMN IF NOT EXISTS compatibility_visible text NOT NULL DEFAULT 'everyone';

CREATE TABLE IF NOT EXISTS public.profile_highlights (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  category text NOT NULL CHECK (pg_catalog.char_length(pg_catalog.btrim(category)) BETWEEN 1 AND 40),
  title text NOT NULL CHECK (pg_catalog.char_length(pg_catalog.btrim(title)) BETWEEN 1 AND 60),
  media_url text NOT NULL CHECK (pg_catalog.char_length(pg_catalog.btrim(media_url)) > 0),
  media_type text NOT NULL DEFAULT 'image' CHECK (media_type IN ('image', 'video')),
  source_post_id text,
  visibility text NOT NULL DEFAULT 'public' CHECK (visibility IN ('public', 'connections', 'private')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS profile_highlights_user_created_idx
  ON public.profile_highlights (user_id, created_at DESC);

ALTER TABLE public.profile_highlights ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.profile_highlights FROM PUBLIC, anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.profile_highlights TO authenticated;

DROP POLICY IF EXISTS profile_highlights_owner_manage ON public.profile_highlights;
CREATE POLICY profile_highlights_owner_manage
  ON public.profile_highlights
  FOR ALL TO authenticated
  USING (user_id = (SELECT auth.uid()))
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1()
  );

DROP POLICY IF EXISTS profile_highlights_viewer_read ON public.profile_highlights;
CREATE POLICY profile_highlights_viewer_read
  ON public.profile_highlights
  FOR SELECT TO authenticated
  USING (
    public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1()
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls c
      WHERE c.control = 'block'
        AND (
          (c.user_id = (SELECT auth.uid()) AND c.target_user_id = profile_highlights.user_id)
          OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = profile_highlights.user_id)
        )
    )
    AND EXISTS (
      SELECT 1
      FROM public.profiles p
      LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
      WHERE p.id = profile_highlights.user_id
        AND COALESCE(p.is_suspended, false) = false
        AND (
          p.id = (SELECT auth.uid())
          OR (
            COALESCE(pv.highlights_visible, 'everyone') <> 'nobody'
            AND (
              (
                profile_highlights.visibility = 'public'
                AND COALESCE(p.is_private, false) = false
                AND COALESCE(pv.profile_visibility, 'connections') <> 'private'
                AND COALESCE(pv.highlights_visible, 'everyone') = 'everyone'
              )
              OR (
                profile_highlights.visibility IN ('public', 'connections')
                AND EXISTS (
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
          )
        )
    )
  );

NOTIFY pgrst, 'reload schema';

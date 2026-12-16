CREATE TABLE IF NOT EXISTS public.media_assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  purpose text NOT NULL CHECK (
    purpose IN (
      'profile_avatar',
      'profile_gallery',
      'profile_cover',
      'community_post',
      'reel',
      'story',
      'chat_attachment',
      'verification'
    )
  ),
  object_key text NOT NULL UNIQUE,
  content_type text NOT NULL,
  byte_size bigint NOT NULL CHECK (byte_size > 0),
  idempotency_key uuid NOT NULL,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'ready', 'deleted')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (owner_id, idempotency_key)
);

CREATE INDEX IF NOT EXISTS media_assets_owner_status_idx
  ON public.media_assets (owner_id, status);

ALTER TABLE public.media_assets ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.media_assets FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.media_assets TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_can_read_media_asset_v1(
  p_media_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_owner_id uuid;
  v_purpose text;
  v_reference text;
BEGIN
  IF v_viewer_id IS NULL OR p_media_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT ma.owner_id, ma.purpose
  INTO v_owner_id, v_purpose
  FROM public.media_assets ma
  WHERE ma.id = p_media_id
    AND ma.status = 'ready';

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF v_viewer_id = v_owner_id THEN
    RETURN true;
  END IF;

  v_reference := 'r2://' || v_owner_id::text || '/' || p_media_id::text;

  CASE v_purpose
    WHEN 'profile_avatar', 'profile_gallery', 'profile_cover' THEN
      RETURN public.is_current_member_active()
        AND public.vyom_can_view_profile_media_v1(v_owner_id);
    WHEN 'chat_attachment' THEN
      RETURN EXISTS (
        SELECT 1
        FROM public.messages m
        JOIN public.conversations c ON c.id = m.conversation_id
        WHERE pg_catalog.strpos(m.content, v_reference) > 0
          AND (
            (
              c.participant_a = v_viewer_id
              AND public.vyom_can_message_user_v1(c.participant_b)
            )
            OR (
              c.participant_b = v_viewer_id
              AND public.vyom_can_message_user_v1(c.participant_a)
            )
          )
      );
    WHEN 'story' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.stories s
          JOIN public.profiles p ON p.id = s.user_id
          WHERE s.media_url = v_reference
            AND s.expires_at > pg_catalog.now()
            AND COALESCE(p.is_suspended, false) = false
            AND (
              (
                COALESCE(p.is_private, false) = false
                AND COALESCE(p.is_incognito, false) = false
              )
              OR EXISTS (
                SELECT 1
                FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id
                  AND uf.target_id = s.user_id
              )
            )
            AND NOT EXISTS (
              SELECT 1
              FROM public.explore_user_controls e
              WHERE e.control = 'block'
                AND (
                  (e.user_id = v_viewer_id AND e.target_user_id = s.user_id)
                  OR (e.target_user_id = v_viewer_id AND e.user_id = s.user_id)
                )
            )
        );
    WHEN 'community_post' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.community_posts cp
          WHERE cp.media_url = v_reference
            AND cp.is_private IS NOT TRUE
            AND (
              (
                cp.community_id IS NULL
                AND cp.visibility = 'public'
              )
              OR (
                cp.community_id IS NOT NULL
                AND cp.visibility = 'circle'
                AND public.is_community_member(cp.community_id)
              )
            )
            AND NOT EXISTS (
              SELECT 1
              FROM public.explore_user_controls e
              WHERE e.control = 'block'
                AND (
                  (e.user_id = v_viewer_id AND e.target_user_id = cp.user_id)
                  OR (e.target_user_id = v_viewer_id AND e.user_id = cp.user_id)
                )
            )
        );
    WHEN 'reel' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.vyom_reels r
          JOIN public.profiles p ON p.id = r.user_id
          WHERE r.video_url = v_reference
            AND COALESCE(p.is_suspended, false) = false
            AND (
              COALESCE(p.is_private, false) = false
              OR EXISTS (
                SELECT 1
                FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id
                  AND uf.target_id = r.user_id
              )
            )
            AND (
              r.user_id = v_viewer_id
              OR COALESCE(p.is_incognito, false) = false
            )
            AND NOT EXISTS (
              SELECT 1
              FROM public.explore_user_controls e
              WHERE e.control = 'block'
                AND (
                  (e.user_id = v_viewer_id AND e.target_user_id = r.user_id)
                  OR (e.target_user_id = v_viewer_id AND e.user_id = r.user_id)
                )
            )
        );
    WHEN 'verification' THEN
      RETURN (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
        AND EXISTS (
          SELECT 1
          FROM public.verification_submissions vs
          WHERE vs.storage_path = v_reference
        );
    ELSE
      RETURN false;
  END CASE;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_can_read_media_asset_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_read_media_asset_v1(uuid)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

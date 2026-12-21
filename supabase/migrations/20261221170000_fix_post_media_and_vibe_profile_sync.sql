-- Fix community_posts / vyom_reels media read helpers and sync profiles.profile_field_sources
-- NOTE: Local migration source only; do NOT deploy without explicit approval.

BEGIN;

-- 1. community_posts uses media_object_key (no media_url column in production)
CREATE OR REPLACE FUNCTION public.vyom_can_read_community_post_media_v1(p_media_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_owner_id uuid;
  v_reference text;
BEGIN
  IF v_viewer_id IS NULL OR p_media_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT ma.owner_id
  INTO v_owner_id
  FROM public.media_assets ma
  WHERE ma.id = p_media_id
    AND ma.purpose = 'community_post'
    AND ma.status = 'ready';

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  IF v_viewer_id = v_owner_id THEN
    RETURN true;
  END IF;

  v_reference := 'r2://' || v_owner_id::text || '/' || p_media_id::text;

  RETURN EXISTS (
    SELECT 1
    FROM public.community_posts cp
    WHERE cp.user_id = v_owner_id
      AND cp.media_object_key = v_reference
      AND public.is_explore_post_visible(cp.id, v_viewer_id)
  );
END;
$function$;

-- 2. Update vyom_can_read_media_asset_v1 reel check to use vyom_reels.object_key
CREATE OR REPLACE FUNCTION public.vyom_can_read_media_asset_v1(p_media_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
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
            (c.participant_a = v_viewer_id AND public.vyom_can_message_user_v1(c.participant_b))
            OR
            (c.participant_b = v_viewer_id AND public.vyom_can_message_user_v1(c.participant_a))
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
              (COALESCE(p.is_private, false) = false AND COALESCE(p.is_incognito, false) = false)
              OR EXISTS (
                SELECT 1 FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id AND uf.target_id = s.user_id::text
              )
            )
            AND NOT EXISTS (
              SELECT 1 FROM public.explore_user_controls e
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
          WHERE cp.user_id = v_owner_id
            AND cp.media_object_key = v_reference
            AND public.is_explore_post_visible(cp.id, v_viewer_id)
        );
    WHEN 'reel' THEN
      RETURN public.is_current_member_active()
        AND EXISTS (
          SELECT 1
          FROM public.vyom_reels r
          JOIN public.profiles p ON p.id = r.user_id
          WHERE r.object_key = v_reference
            AND r.status = 'published'
            AND COALESCE(p.is_suspended, false) = false
            AND (
              COALESCE(p.is_private, false) = false
              OR EXISTS (
                SELECT 1 FROM public.user_follows uf
                WHERE uf.follower_id = v_viewer_id AND uf.target_id = r.user_id::text
              )
            )
            AND (r.user_id = v_viewer_id OR COALESCE(p.is_incognito, false) = false)
            AND NOT EXISTS (
              SELECT 1 FROM public.explore_user_controls e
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
          SELECT 1 FROM public.verification_submissions vs
          WHERE vs.storage_path = v_reference
        );
    ELSE
      RETURN false;
  END CASE;
END;
$function$;

-- 3. Backfill profile_field_sources->>'age' = 'USER PROVIDED' for verified accounts
UPDATE public.profiles p
SET profile_type = COALESCE(NULLIF(p.profile_type, ''), 'real_user'),
    profile_field_sources = COALESCE(p.profile_field_sources, '{}'::jsonb) || jsonb_build_object('age', 'USER PROVIDED')
FROM public.user_profiles up
WHERE up.user_id = p.id
  AND up.date_of_birth_private IS NOT NULL
  AND up.age_verification_status IN ('age_verified', 'active')
  AND (p.profile_field_sources ->> 'age') IS DISTINCT FROM 'USER PROVIDED';

COMMIT;

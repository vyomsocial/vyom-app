BEGIN;

ALTER TABLE public.community_posts
  ADD COLUMN IF NOT EXISTS media_object_key text;

CREATE OR REPLACE FUNCTION public.vyom_can_read_community_post_media_v1(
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
      AND (
        cp.media_object_key = v_reference
        OR cp.media_url = v_reference
      )
      AND public.is_explore_post_visible(cp.id, v_viewer_id)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_can_read_community_post_media_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_read_community_post_media_v1(uuid)
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;

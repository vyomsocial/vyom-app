-- Fix is_explore_post_visible to accept visibility = 'circle' (matching
-- community_posts_visibility_read_guard_v1 and client createCommunityPost)
-- as well as legacy 'community'.

CREATE OR REPLACE FUNCTION public.is_explore_post_visible(p_post_id uuid, p_viewer_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_viewer_id IS NOT NULL
    AND p_viewer_id = (SELECT auth.uid())
    AND public.is_current_member_active()
    AND EXISTS (
      SELECT 1
      FROM public.community_posts p
      JOIN public.discoverable_profiles_v2 author ON author.id = p.user_id
      WHERE p.id = p_post_id
        AND author.age >= 18
        AND p.moderation_status = 'published'
        AND (
          (p.visibility = 'public' AND p.community_id IS NULL)
          OR (
            p.visibility IN ('circle', 'community')
            AND p.community_id IS NOT NULL
            AND public.is_community_member(p.community_id)
          )
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.explore_user_controls c
          WHERE c.user_id = p_viewer_id
            AND c.target_user_id = p.user_id
            AND c.control IN ('block', 'mute')
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.explore_hidden_posts h
          WHERE h.user_id = p_viewer_id AND h.post_id = p.id
        )
        AND NOT EXISTS (
          SELECT 1 FROM public.explore_user_controls c
          WHERE c.user_id = p.user_id
            AND c.target_user_id = p_viewer_id
            AND c.control = 'block'
        )
    );
$$;

NOTIFY pgrst, 'reload schema';

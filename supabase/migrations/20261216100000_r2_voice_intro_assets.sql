BEGIN;

ALTER TABLE public.media_assets
  DROP CONSTRAINT IF EXISTS media_assets_purpose_check;

ALTER TABLE public.media_assets
  ADD CONSTRAINT media_assets_purpose_check CHECK (
    purpose IN (
      'profile_avatar',
      'profile_gallery',
      'profile_cover',
      'community_post',
      'reel',
      'story',
      'chat_attachment',
      'voice_intro',
      'verification'
    )
  );

CREATE OR REPLACE FUNCTION public.vyom_can_upload_voice_intro_v1()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT auth.uid() IS NOT NULL
    AND public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1();
$$;

REVOKE ALL ON FUNCTION public.vyom_can_upload_voice_intro_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_upload_voice_intro_v1()
  TO authenticated;

CREATE OR REPLACE FUNCTION public.vyom_can_read_voice_intro_v1(
  p_media_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT auth.uid() IS NOT NULL
    AND public.is_current_member_active()
    AND private.vyom_current_user_is_adult_v1()
    AND EXISTS (
      SELECT 1
      FROM public.media_assets ma
      JOIN public.voice_profile_assets v
        ON v.user_id = ma.owner_id
       AND v.object_path =
         'r2://' || ma.owner_id::text || '/' || ma.id::text
      JOIN public.profiles owner_profile ON owner_profile.id = ma.owner_id
      WHERE ma.id = p_media_id
        AND ma.purpose = 'voice_intro'
        AND ma.status = 'ready'
        AND private.vyom_user_is_adult_v1(ma.owner_id)
        AND COALESCE(owner_profile.is_suspended, false) = false
        AND (
          v.user_id = auth.uid()
          OR v.visibility = 'public'
          OR (
            v.visibility = 'connections'
            AND EXISTS (
              SELECT 1
              FROM public.user_follows uf
              WHERE uf.follower_id = auth.uid()
                AND uf.target_id::text = v.user_id::text
            )
          )
        )
        AND NOT EXISTS (
          SELECT 1
          FROM public.explore_user_controls e
          WHERE e.control = 'block'
            AND (
              (e.user_id = auth.uid() AND e.target_user_id = v.user_id)
              OR (e.target_user_id = auth.uid() AND e.user_id = v.user_id)
            )
        )
    );
$$;

REVOKE ALL ON FUNCTION public.vyom_can_read_voice_intro_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_read_voice_intro_v1(uuid)
  TO authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;

-- Limit the shared photos bucket to the documented 10 MB maximum while
-- retaining the image and video MIME types used by posts and Vibe reels.

CREATE OR REPLACE FUNCTION public.vyom_photos_upload_allowed_v2(
  p_object_name text,
  p_mime_type text,
  p_size text,
  p_user_id uuid
)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT public.vyom_photos_upload_allowed_v1(
      p_object_name, p_mime_type, p_user_id
    )
    AND CASE
      WHEN COALESCE(p_size, '') ~ '^[0-9]+$'
        THEN p_size::bigint <= 10485760
      ELSE false
    END;
$$;

REVOKE ALL ON FUNCTION public.vyom_photos_upload_allowed_v2(
  text, text, text, uuid
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_photos_upload_allowed_v2(
  text, text, text, uuid
) TO authenticated;

INSERT INTO storage.buckets AS existing_bucket (
  id, name, public, file_size_limit, allowed_mime_types
)
VALUES (
  'photos',
  'photos',
  false,
  10485760,
  ARRAY[
    'image/jpeg', 'image/png', 'image/webp',
    'video/mp4', 'video/quicktime', 'video/mov',
    'video/m4v', 'video/x-m4v'
  ]::text[]
)
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = COALESCE(
      CASE
        WHEN existing_bucket.file_size_limit IS NULL
          THEN EXCLUDED.file_size_limit
        ELSE LEAST(
          existing_bucket.file_size_limit,
          EXCLUDED.file_size_limit
        )
      END,
      EXCLUDED.file_size_limit
    ),
    allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS vyom_photos_media_insert_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_insert_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_update_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_update_guard_v1 ON storage.objects;

CREATE POLICY vyom_photos_media_insert_v1
  ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v2(
      name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
    )
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  );

CREATE POLICY vyom_photos_media_insert_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id <> 'photos'
    OR (
      public.vyom_photos_upload_allowed_v2(
        name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  );

CREATE POLICY vyom_photos_media_update_v1
  ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v2(
      name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
    )
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  )
  WITH CHECK (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v2(
      name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
    )
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  );

CREATE POLICY vyom_photos_media_update_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (
    bucket_id <> 'photos'
    OR (
      public.vyom_photos_upload_allowed_v2(
        name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  )
  WITH CHECK (
    bucket_id <> 'photos'
    OR (
      public.vyom_photos_upload_allowed_v2(
        name, metadata ->> 'mimetype', metadata ->> 'size', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  );

-- Keep mixed post/reel media in `photos`; serve it through RLS-authorized
-- signed URLs. Profile-only media and chat uploads use private buckets.
-- Existing profile-photo URLs are indexed below; no objects are copied or
-- deleted. Deploy the signed-URL-capable client before relying on private reads.
-- Rollback must not mark `photos` public until protected references are migrated
-- or removed; doing so would re-expose legacy private profile photos.

CREATE TABLE IF NOT EXISTS public.vyom_private_profile_media_objects (
  bucket_id text NOT NULL CHECK (bucket_id = 'photos'),
  object_name text NOT NULL,
  owner_id uuid NOT NULL,
  recorded_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (bucket_id, object_name, owner_id)
);

REVOKE ALL ON TABLE public.vyom_private_profile_media_objects
  FROM PUBLIC, anon, authenticated;
ALTER TABLE public.vyom_private_profile_media_objects
  ENABLE ROW LEVEL SECURITY;

WITH profile_references AS (
  SELECT p.id AS owner_id, p.avatar_url AS media_reference
  FROM public.profiles p
  WHERE p.avatar_url IS NOT NULL
  UNION ALL
  SELECT p.id, p.cover_url
  FROM public.profiles p
  WHERE p.cover_url IS NOT NULL
  UNION ALL
  SELECT p.id, avatar_url.value
  FROM public.profiles p
  CROSS JOIN LATERAL pg_catalog.unnest(
    COALESCE(p.avatar_urls, ARRAY[]::text[])
  ) AS avatar_url(value)
  UNION ALL
  SELECT pm.user_id, pm.storage_reference
  FROM public.profile_media pm
),
parsed_references AS (
  SELECT
    owner_id,
    CASE
      WHEN pg_catalog.strpos(
        media_reference,
        '/storage/v1/object/public/photos/'
      ) > 0 THEN pg_catalog.substr(
        media_reference,
        pg_catalog.strpos(
          media_reference,
          '/storage/v1/object/public/photos/'
        ) + pg_catalog.length('/storage/v1/object/public/photos/')
      )
      WHEN media_reference LIKE 'photos/%'
        THEN pg_catalog.substr(media_reference, 8)
      ELSE NULL
    END AS object_name
  FROM profile_references
)
INSERT INTO public.vyom_private_profile_media_objects (
  bucket_id, object_name, owner_id
)
SELECT DISTINCT
  'photos',
  pg_catalog.split_part(object_name, '?', 1),
  owner_id
FROM parsed_references
WHERE object_name IS NOT NULL
  AND pg_catalog.split_part(object_name, '?', 1) <> ''
  AND pg_catalog.split_part(object_name, '/', 1) = owner_id::text
ON CONFLICT (bucket_id, object_name, owner_id) DO NOTHING;

CREATE OR REPLACE FUNCTION public.vyom_record_private_profile_media_ref_v1(
  p_owner_id uuid,
  p_media_reference text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_object_name text;
  v_public_prefix constant text := '/storage/v1/object/public/photos/';
  v_signed_prefix constant text := '/storage/v1/object/sign/photos/';
BEGIN
  IF p_owner_id IS NULL OR p_media_reference IS NULL THEN
    RETURN;
  END IF;

  IF pg_catalog.strpos(p_media_reference, v_public_prefix) > 0 THEN
    v_object_name := pg_catalog.substr(
      p_media_reference,
      pg_catalog.strpos(p_media_reference, v_public_prefix)
        + pg_catalog.length(v_public_prefix)
    );
  ELSIF pg_catalog.strpos(p_media_reference, v_signed_prefix) > 0 THEN
    v_object_name := pg_catalog.substr(
      p_media_reference,
      pg_catalog.strpos(p_media_reference, v_signed_prefix)
        + pg_catalog.length(v_signed_prefix)
    );
  ELSIF p_media_reference LIKE 'photos/%' THEN
    v_object_name := pg_catalog.substr(p_media_reference, 8);
  ELSE
    RETURN;
  END IF;

  v_object_name := pg_catalog.split_part(v_object_name, '?', 1);
  IF v_object_name = ''
     OR pg_catalog.split_part(v_object_name, '/', 1) <> p_owner_id::text THEN
    RETURN;
  END IF;

  INSERT INTO public.vyom_private_profile_media_objects (
    bucket_id, object_name, owner_id
  )
  VALUES ('photos', v_object_name, p_owner_id)
  ON CONFLICT (bucket_id, object_name, owner_id) DO NOTHING;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_capture_profile_media_refs_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_reference text;
BEGIN
  IF TG_TABLE_NAME = 'profiles' THEN
    PERFORM public.vyom_record_private_profile_media_ref_v1(
      NEW.id,
      NEW.avatar_url
    );
    PERFORM public.vyom_record_private_profile_media_ref_v1(
      NEW.id,
      NEW.cover_url
    );
    FOREACH v_reference IN ARRAY
      COALESCE(NEW.avatar_urls, ARRAY[]::text[])
    LOOP
      PERFORM public.vyom_record_private_profile_media_ref_v1(
        NEW.id,
        v_reference
      );
    END LOOP;
  ELSE
    PERFORM public.vyom_record_private_profile_media_ref_v1(
      NEW.user_id,
      NEW.storage_reference
    );
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_record_private_profile_media_ref_v1(
  uuid, text
) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.vyom_capture_profile_media_refs_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_profiles_capture_media_refs_v1
  ON public.profiles;
CREATE TRIGGER vyom_profiles_capture_media_refs_v1
  AFTER INSERT OR UPDATE OF avatar_url, avatar_urls, cover_url
  ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_capture_profile_media_refs_v1();

DROP TRIGGER IF EXISTS vyom_profile_media_capture_refs_v1
  ON public.profile_media;
CREATE TRIGGER vyom_profile_media_capture_refs_v1
  AFTER INSERT OR UPDATE OF storage_reference
  ON public.profile_media
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_capture_profile_media_refs_v1();

CREATE OR REPLACE FUNCTION public.vyom_can_view_profile_media_v1(
  p_owner_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_profile_private boolean;
  v_photo_visibility text;
BEGIN
  IF v_viewer_id IS NULL OR p_owner_id IS NULL THEN
    RETURN false;
  END IF;
  IF v_viewer_id = p_owner_id THEN
    RETURN true;
  END IF;

  SELECT
    COALESCE(p.is_private, false)
      OR COALESCE(pv.profile_visibility = 'private', false),
    CASE
      WHEN COALESCE(p.is_private, false)
        OR COALESCE(pv.profile_visibility = 'private', false)
      THEN COALESCE(pv.photo_visibility, 'connections')
      ELSE COALESCE(pv.photo_visibility, 'everyone')
    END
  INTO v_profile_private, v_photo_visibility
  FROM public.profiles p
  LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
  WHERE p.id = p_owner_id;

  IF NOT FOUND
     OR v_photo_visibility NOT IN ('everyone', 'connections', 'private')
     OR EXISTS (
       SELECT 1
       FROM public.explore_user_controls c
       WHERE c.control = 'block'
         AND (
           (c.user_id = v_viewer_id AND c.target_user_id = p_owner_id)
           OR (c.user_id = p_owner_id AND c.target_user_id = v_viewer_id)
         )
     ) THEN
    RETURN false;
  END IF;

  IF v_photo_visibility = 'private' THEN
    RETURN false;
  END IF;

  IF NOT v_profile_private AND v_photo_visibility = 'everyone' THEN
    RETURN true;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_viewer_id AND fr.recipient_id = p_owner_id)
        OR (fr.requester_id = p_owner_id AND fr.recipient_id = v_viewer_id)
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_profile_media_path_read_v1(
  p_object_name text
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_owner_text text := pg_catalog.split_part(COALESCE(p_object_name, ''), '/', 1);
BEGIN
  IF v_owner_text !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN false;
  END IF;

  RETURN public.vyom_can_view_profile_media_v1(v_owner_text::uuid);
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_private_profile_photo_object_v1(
  p_object_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT p_object_name IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.vyom_private_profile_media_objects pm
      WHERE pm.bucket_id = 'photos'
        AND pm.object_name = p_object_name
    );
$$;

CREATE OR REPLACE FUNCTION public.vyom_chat_media_path_read_v1(
  p_object_name text
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_conversation_id text :=
    pg_catalog.split_part(COALESCE(p_object_name, ''), '/', 2);
BEGIN
  IF auth.uid() IS NULL OR p_object_name IS NULL THEN
    RETURN false;
  END IF;

  IF v_conversation_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN EXISTS (
      SELECT 1
      FROM public.messages m
      JOIN public.conversations c ON c.id = m.conversation_id
      WHERE m.conversation_id = v_conversation_id
        AND pg_catalog.strpos(m.content, p_object_name) > 0
        AND (
          (
            c.participant_a = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_b)
          )
          OR
          (
            c.participant_b = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_a)
          )
        )
    );
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.messages m
    JOIN public.conversations c ON c.id = m.conversation_id
    WHERE pg_catalog.strpos(m.content, p_object_name) > 0
      AND (
        (
          c.participant_a = auth.uid()
          AND public.vyom_can_message_user_v1(c.participant_b)
        )
        OR
        (
          c.participant_b = auth.uid()
          AND public.vyom_can_message_user_v1(c.participant_a)
        )
      )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_chat_media_path_insert_v1(
  p_object_name text
)
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_conversation_id text;
  v_uploader_id text;
BEGIN
  IF auth.uid() IS NULL OR p_object_name IS NULL
     OR pg_catalog.split_part(p_object_name, '/', 1) <> 'chat' THEN
    RETURN false;
  END IF;

  v_conversation_id := pg_catalog.split_part(p_object_name, '/', 2);
  v_uploader_id := pg_catalog.split_part(p_object_name, '/', 3);

  IF v_uploader_id = auth.uid()::text
     AND pg_catalog.split_part(p_object_name, '/', 4) <> ''
     AND pg_catalog.array_length(
       pg_catalog.string_to_array(p_object_name, '/'), 1
     ) = 4
     AND pg_catalog.split_part(p_object_name, '/', 4)
       ~ '^[A-Za-z0-9_.-]+$'
     AND v_conversation_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE c.id = v_conversation_id
        AND (
          (c.participant_a = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_b))
          OR
          (c.participant_b = auth.uid()
            AND public.vyom_can_message_user_v1(c.participant_a))
        )
    );
  END IF;

  -- Compatibility for existing app versions; legacy objects remain unreadable
  -- unless a message references them in an authorized conversation.
  RETURN pg_catalog.split_part(p_object_name, '/', 3) = ''
    AND pg_catalog.split_part(p_object_name, '/', 2)
      LIKE 'chat_' || auth.uid()::text || '_%';
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_chat_media_path_owner_v1(
  p_object_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT auth.uid() IS NOT NULL
    AND p_object_name IS NOT NULL
    AND pg_catalog.split_part(p_object_name, '/', 1) = 'chat'
    AND (
      pg_catalog.split_part(p_object_name, '/', 3) = auth.uid()::text
      OR (
        pg_catalog.split_part(p_object_name, '/', 3) = ''
        AND pg_catalog.split_part(p_object_name, '/', 2)
          LIKE 'chat_' || auth.uid()::text || '_%'
      )
    );
$$;

CREATE OR REPLACE FUNCTION public.vyom_photos_upload_allowed_v1(
  p_object_name text,
  p_mime_type text,
  p_user_id uuid
)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT p_user_id IS NOT NULL
    AND (
      (
        p_object_name ~ (
          '^' || p_user_id::text || '/[A-Za-z0-9_.-]+$'
        )
        AND p_mime_type = ANY (
          ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
        )
      )
      OR (
        p_object_name ~ (
          '^reels/' || p_user_id::text || '/[A-Za-z0-9_.-]+$'
        )
        AND p_mime_type = ANY (
          ARRAY[
            'video/mp4', 'video/quicktime', 'video/mov',
            'video/m4v', 'video/x-m4v'
          ]::text[]
        )
      )
    );
$$;

REVOKE ALL ON FUNCTION public.vyom_can_view_profile_media_v1(uuid)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_profile_media_path_read_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_private_profile_photo_object_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_chat_media_path_read_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_chat_media_path_insert_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_chat_media_path_owner_v1(text)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.vyom_photos_upload_allowed_v1(
  text, text, uuid
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_view_profile_media_v1(uuid)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_profile_media_path_read_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_private_profile_photo_object_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_private_profile_photo_object_v1(text)
  TO anon;
GRANT EXECUTE ON FUNCTION public.vyom_chat_media_path_read_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_chat_media_path_insert_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_chat_media_path_owner_v1(text)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_photos_upload_allowed_v1(
  text, text, uuid
) TO authenticated;

INSERT INTO storage.buckets (
  id, name, public, file_size_limit, allowed_mime_types
)
VALUES
  (
    'private-profile-media',
    'private-profile-media',
    false,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
  ),
  (
    'profile-photos',
    'profile-photos',
    false,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
  ),
  (
    'avatars',
    'avatars',
    false,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp']::text[]
  )
ON CONFLICT (id) DO UPDATE
SET public = false,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public)
VALUES ('photos', 'photos', false)
ON CONFLICT (id) DO UPDATE SET public = false;

-- storage.objects already has RLS enabled by Supabase storage_admin.

DROP POLICY IF EXISTS profile_photos_public_read ON storage.objects;
DROP POLICY IF EXISTS profile_photos_auth_insert ON storage.objects;
DROP POLICY IF EXISTS profile_photos_auth_update ON storage.objects;
DROP POLICY IF EXISTS profile_photos_auth_delete ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_select_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_select_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_public_read_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_private_profile_read_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_avatars_public_read_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_insert_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_insert_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_update_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_delete_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_private_media_delete_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_insert_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_insert_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_update_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_update_guard_v1 ON storage.objects;
DROP POLICY IF EXISTS vyom_photos_media_delete_guard_v1 ON storage.objects;

CREATE POLICY vyom_private_media_select_v1
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    (
      bucket_id IN ('private-profile-media', 'avatars')
      AND public.vyom_profile_media_path_read_v1(name)
    )
    OR (
      bucket_id = 'profile-photos'
      AND public.vyom_chat_media_path_read_v1(name)
    )
    OR (
      bucket_id = 'photos'
      AND public.vyom_private_profile_photo_object_v1(name)
      AND public.vyom_profile_media_path_read_v1(name)
    )
  );

CREATE POLICY vyom_photos_public_read_v1
  ON storage.objects
  FOR SELECT TO public
  USING (
    bucket_id = 'photos'
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  );

CREATE POLICY vyom_photos_private_profile_read_v1
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'photos'
    AND public.vyom_private_profile_photo_object_v1(name)
    AND public.vyom_profile_media_path_read_v1(name)
  );

CREATE POLICY vyom_photos_media_insert_v1
  ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v1(
      name, metadata ->> 'mimetype', auth.uid()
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
      public.vyom_photos_upload_allowed_v1(
        name, metadata ->> 'mimetype', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  );

CREATE POLICY vyom_photos_media_update_v1
  ON storage.objects
  FOR UPDATE TO authenticated
  USING (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v1(
      name, metadata ->> 'mimetype', auth.uid()
    )
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  )
  WITH CHECK (
    bucket_id = 'photos'
    AND public.vyom_photos_upload_allowed_v1(
      name, metadata ->> 'mimetype', auth.uid()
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
      public.vyom_photos_upload_allowed_v1(
        name, metadata ->> 'mimetype', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  )
  WITH CHECK (
    bucket_id <> 'photos'
    OR (
      public.vyom_photos_upload_allowed_v1(
        name, metadata ->> 'mimetype', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  );

CREATE POLICY vyom_private_media_select_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR SELECT TO public
  USING (
    bucket_id NOT IN (
      'private-profile-media', 'avatars', 'profile-photos', 'photos'
    )
    OR (
      bucket_id = 'photos'
      AND (
        NOT public.vyom_private_profile_photo_object_v1(name)
        OR (
          auth.uid() IS NOT NULL
          AND public.vyom_profile_media_path_read_v1(name)
        )
      )
    )
    OR (
      bucket_id = 'avatars'
      AND auth.uid() IS NOT NULL
      AND public.vyom_profile_media_path_read_v1(name)
    )
    OR (
      auth.uid() IS NOT NULL
      AND (
        (
          bucket_id = 'private-profile-media'
          AND public.vyom_profile_media_path_read_v1(name)
        )
        OR (
          bucket_id = 'profile-photos'
          AND public.vyom_chat_media_path_read_v1(name)
        )
      )
    )
  );

CREATE POLICY vyom_private_media_insert_v1
  ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    (
      bucket_id = 'private-profile-media'
      AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
      AND name ~ (
        '^' || auth.uid()::text || '/(avatar|gallery|cover)/[A-Za-z0-9_.-]+$'
      )
      AND metadata ->> 'mimetype'
        = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
      AND CASE
        WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
          THEN (metadata ->> 'size')::bigint <= 10485760
        ELSE false
      END
    )
    OR (
      bucket_id = 'avatars'
      AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
      AND name ~ (
        '^' || auth.uid()::text || '/[A-Za-z0-9_.-]+$'
      )
      AND metadata ->> 'mimetype'
        = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
      AND CASE
        WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
          THEN (metadata ->> 'size')::bigint <= 10485760
        ELSE false
      END
    )
    OR (
      bucket_id = 'profile-photos'
      AND public.vyom_chat_media_path_insert_v1(name)
      AND metadata ->> 'mimetype'
        = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
      AND CASE
        WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
          THEN (metadata ->> 'size')::bigint <= 10485760
        ELSE false
      END
    )
  );

CREATE POLICY vyom_private_media_insert_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR INSERT TO public
  WITH CHECK (
    bucket_id NOT IN ('private-profile-media', 'avatars', 'profile-photos')
    OR (
      auth.uid() IS NOT NULL
      AND (
        (
          bucket_id = 'private-profile-media'
          AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
          AND name ~ (
            '^' || auth.uid()::text || '/(avatar|gallery|cover)/[A-Za-z0-9_.-]+$'
          )
          AND metadata ->> 'mimetype'
            = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
          AND CASE
            WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
              THEN (metadata ->> 'size')::bigint <= 10485760
            ELSE false
          END
        )
        OR (
          bucket_id = 'avatars'
          AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
          AND name ~ (
            '^' || auth.uid()::text || '/[A-Za-z0-9_.-]+$'
          )
          AND metadata ->> 'mimetype'
            = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
          AND CASE
            WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
              THEN (metadata ->> 'size')::bigint <= 10485760
            ELSE false
          END
        )
        OR (
          bucket_id = 'profile-photos'
          AND public.vyom_chat_media_path_insert_v1(name)
          AND metadata ->> 'mimetype'
            = ANY (ARRAY['image/jpeg', 'image/png', 'image/webp']::text[])
          AND CASE
            WHEN COALESCE(metadata ->> 'size', '') ~ '^[0-9]+$'
              THEN (metadata ->> 'size')::bigint <= 10485760
            ELSE false
          END
        )
      )
    )
  );

CREATE POLICY vyom_private_media_update_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR UPDATE TO public
  USING (
    bucket_id NOT IN ('private-profile-media', 'avatars', 'profile-photos')
  )
  WITH CHECK (
    bucket_id NOT IN ('private-profile-media', 'avatars', 'profile-photos')
  );

CREATE POLICY vyom_private_media_delete_v1
  ON storage.objects
  FOR DELETE TO authenticated
  USING (
    (
      bucket_id IN ('private-profile-media', 'avatars')
      AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
    )
    OR (
      bucket_id = 'profile-photos'
      AND public.vyom_chat_media_path_owner_v1(name)
    )
  );

CREATE POLICY vyom_private_media_delete_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR DELETE TO public
  USING (
    bucket_id NOT IN ('private-profile-media', 'avatars', 'profile-photos')
    OR (
      auth.uid() IS NOT NULL
      AND (
        (
          bucket_id IN ('private-profile-media', 'avatars')
          AND pg_catalog.split_part(name, '/', 1) = auth.uid()::text
        )
        OR (
          bucket_id = 'profile-photos'
          AND public.vyom_chat_media_path_owner_v1(name)
        )
      )
    )
  );

CREATE POLICY vyom_photos_media_delete_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR DELETE TO authenticated
  USING (
    bucket_id <> 'photos'
    OR (
      public.vyom_photos_upload_allowed_v1(
        name, metadata ->> 'mimetype', auth.uid()
      )
      AND NOT public.vyom_private_profile_photo_object_v1(name)
    )
  );

NOTIFY pgrst, 'reload schema';

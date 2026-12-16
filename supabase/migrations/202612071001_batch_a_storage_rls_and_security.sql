-- Batch A: Storage, RLS, View Invoker, and Cleanup Security Fixes
-- Findings covered: P1-09, P2-01, P2-02, P2-03, P2-04, P2-05, P2-06

-- 1. P1-09: Allow authenticated owners to delete their own private profile photos
-- while preserving upload/ownership validation.
DROP POLICY IF EXISTS vyom_photos_media_delete_guard_v1 ON storage.objects;
CREATE POLICY vyom_photos_media_delete_guard_v1
  ON storage.objects
  AS RESTRICTIVE
  FOR DELETE TO authenticated
  USING (
    bucket_id <> 'photos'
    OR public.vyom_photos_upload_allowed_v1(
      name,
      metadata ->> 'mimetype',
      auth.uid()
    )
  );

-- 2. P2-06: Cascade-delete vyom_private_profile_media_objects when auth user is deleted
-- and remove stale index entries when a storage object is deleted.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'vyom_private_profile_media_objects_owner_fk'
      AND conrelid = 'public.vyom_private_profile_media_objects'::regclass
  ) THEN
    DELETE FROM public.vyom_private_profile_media_objects pm
    WHERE NOT EXISTS (
      SELECT 1 FROM auth.users u WHERE u.id = pm.owner_id
    );

    ALTER TABLE public.vyom_private_profile_media_objects
      ADD CONSTRAINT vyom_private_profile_media_objects_owner_fk
      FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_cleanup_private_profile_media_on_delete_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF OLD.bucket_id = 'photos' THEN
    DELETE FROM public.vyom_private_profile_media_objects
    WHERE bucket_id = OLD.bucket_id
      AND object_name = OLD.name;
  END IF;
  RETURN OLD;
END;
$$;

DROP TRIGGER IF EXISTS trg_vyom_cleanup_private_profile_media_on_delete_v1
  ON storage.objects;
CREATE TRIGGER trg_vyom_cleanup_private_profile_media_on_delete_v1
  AFTER DELETE ON storage.objects
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_cleanup_private_profile_media_on_delete_v1();

-- 3. P2-05: Restrict photos bucket SELECT to authenticated users instead of public/anon.
DROP POLICY IF EXISTS vyom_photos_public_read_v1 ON storage.objects;
CREATE POLICY vyom_photos_public_read_v1
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'photos'
    AND NOT public.vyom_private_profile_photo_object_v1(name)
  );

-- 4. P2-04: Enforce explicit file_size_limit (50 MiB) on verification-docs bucket.
UPDATE storage.buckets
SET file_size_limit = 52428800
WHERE id = 'verification-docs';

-- 5. P2-01: Enforce security_invoker = true on discoverable_profiles_v2.
ALTER VIEW public.discoverable_profiles_v2
  SET (security_invoker = true);

-- 6. P2-02: Enforce block check and active-member check in delete_conversation_messages_v1.
CREATE OR REPLACE FUNCTION public.delete_conversation_messages_v1(
  p_conversation_id text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_partner_id uuid;
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required'
      USING ERRCODE = '42501';
  END IF;

  IF NOT public.is_current_member_active() THEN
    RAISE EXCEPTION 'Account is not active'
      USING ERRCODE = '42501';
  END IF;

  SELECT CASE
    WHEN c.participant_a = v_my_id THEN c.participant_b
    ELSE c.participant_a
  END
  INTO v_partner_id
  FROM public.conversations c
  WHERE c.id = p_conversation_id
    AND (c.participant_a = v_my_id OR c.participant_b = v_my_id);

  IF v_partner_id IS NULL THEN
    RAISE EXCEPTION 'Conversation not found or access denied'
      USING ERRCODE = '42501';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.explore_user_controls e
    WHERE e.control = 'block'
      AND (
        (e.user_id = v_my_id AND e.target_user_id = v_partner_id)
        OR (e.target_user_id = v_my_id AND e.user_id = v_partner_id)
      )
  ) THEN
    RAISE EXCEPTION 'Action not permitted for blocked conversation'
      USING ERRCODE = '42501';
  END IF;

  DELETE FROM public.messages
  WHERE conversation_id = p_conversation_id;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_conversation_messages_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_conversation_messages_v1(text) TO authenticated;

-- 7. P2-03: Tighten calls_read_participant to active members without blocks.
DROP POLICY IF EXISTS calls_read_participant ON public.calls;
CREATE POLICY calls_read_participant
  ON public.calls
  FOR SELECT TO authenticated
  USING (
    public.is_current_member_active()
    AND (caller_id = auth.uid() OR receiver_id = auth.uid())
    AND NOT EXISTS (
      SELECT 1
      FROM public.explore_user_controls e
      WHERE e.control = 'block'
        AND (
          (e.user_id = caller_id AND e.target_user_id = receiver_id)
          OR (e.user_id = receiver_id AND e.target_user_id = caller_id)
        )
    )
  );

NOTIFY pgrst, 'reload schema';

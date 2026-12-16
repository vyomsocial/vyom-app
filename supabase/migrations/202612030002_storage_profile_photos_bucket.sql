-- Ensure public.profile-photos storage bucket exists for chat & profile photo uploads
INSERT INTO storage.buckets (id, name, public)
VALUES ('profile-photos', 'profile-photos', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS profile_photos_public_read ON storage.objects;
CREATE POLICY profile_photos_public_read
  ON storage.objects
  FOR SELECT
  TO public
  USING (bucket_id = 'profile-photos');

DROP POLICY IF EXISTS profile_photos_auth_insert ON storage.objects;
CREATE POLICY profile_photos_auth_insert
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (bucket_id = 'profile-photos');

DROP POLICY IF EXISTS profile_photos_auth_update ON storage.objects;
CREATE POLICY profile_photos_auth_update
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (bucket_id = 'profile-photos' AND owner = auth.uid())
  WITH CHECK (bucket_id = 'profile-photos' AND owner = auth.uid());

DROP POLICY IF EXISTS profile_photos_auth_delete ON storage.objects;
CREATE POLICY profile_photos_auth_delete
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (bucket_id = 'profile-photos' AND owner = auth.uid());

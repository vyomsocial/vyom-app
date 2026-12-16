CREATE TABLE IF NOT EXISTS public.verification_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  storage_path text NOT NULL UNIQUE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'rejected')),
  submitted_at timestamptz NOT NULL DEFAULT now(),
  reviewed_at timestamptz,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

ALTER TABLE public.verification_submissions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS verification_submissions_select_own
  ON public.verification_submissions;
CREATE POLICY verification_submissions_select_own
  ON public.verification_submissions
  FOR SELECT TO authenticated
  USING (user_id = auth.uid());

DROP POLICY IF EXISTS verification_submissions_admin_select
  ON public.verification_submissions;
CREATE POLICY verification_submissions_admin_select
  ON public.verification_submissions
  FOR SELECT TO authenticated
  USING ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin');

DROP POLICY IF EXISTS verification_submissions_insert_own
  ON public.verification_submissions;
CREATE POLICY verification_submissions_insert_own
  ON public.verification_submissions
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND status = 'pending'
    AND reviewed_at IS NULL
    AND reviewed_by IS NULL
  );

REVOKE ALL ON public.verification_submissions FROM anon;
GRANT SELECT, INSERT ON public.verification_submissions TO authenticated;

CREATE OR REPLACE FUNCTION public.review_verification_submission(
  p_submission_id uuid,
  p_decision text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  reviewed_user_id uuid;
BEGIN
  IF (auth.jwt() -> 'app_metadata' ->> 'role') IS DISTINCT FROM 'admin' THEN
    RAISE EXCEPTION 'Only Trust & Safety admins can review verification submissions';
  END IF;

  IF p_decision IS NULL OR p_decision NOT IN ('approved', 'rejected') THEN
    RAISE EXCEPTION 'Decision must be approved or rejected';
  END IF;

  UPDATE public.verification_submissions
  SET status = p_decision,
      reviewed_at = pg_catalog.now(),
      reviewed_by = auth.uid()
  WHERE id = p_submission_id
    AND status = 'pending'
  RETURNING user_id INTO reviewed_user_id;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  UPDATE public.profiles
  SET is_verified = (p_decision = 'approved'),
      updated_at = pg_catalog.now()
  WHERE id = reviewed_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Profile for verification submission was not found';
  END IF;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.review_verification_submission(uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.review_verification_submission(uuid, text)
  TO authenticated;

INSERT INTO storage.buckets (id, name, public)
VALUES ('verification-docs', 'verification-docs', false)
ON CONFLICT (id) DO UPDATE SET public = false;

DO $$
DECLARE
  existing_policy record;
BEGIN
  FOR existing_policy IN
    SELECT policyname
    FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND (
        COALESCE(qual, '') ILIKE '%verification-docs%'
        OR COALESCE(with_check, '') ILIKE '%verification-docs%'
      )
  LOOP
    EXECUTE format(
      'DROP POLICY %I ON storage.objects',
      existing_policy.policyname
    );
  END LOOP;
END;
$$;

DROP POLICY IF EXISTS verification_docs_insert_own
  ON storage.objects;
CREATE POLICY verification_docs_insert_own
  ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'verification-docs'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS verification_docs_select_own
  ON storage.objects;
CREATE POLICY verification_docs_select_own
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'verification-docs'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS verification_docs_select_admin
  ON storage.objects;
CREATE POLICY verification_docs_select_admin
  ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'verification-docs'
    AND (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'
  );

DROP POLICY IF EXISTS verification_docs_delete_own
  ON storage.objects;
CREATE POLICY verification_docs_delete_own
  ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'verification-docs'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

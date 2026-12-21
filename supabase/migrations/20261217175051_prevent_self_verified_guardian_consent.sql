CREATE OR REPLACE FUNCTION private.vyom_guard_guardian_consent_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NOT NULL
     AND pg_catalog.current_setting(
       'vyom.guardian_consent_bypass',
       true
     ) IS DISTINCT FROM 'true' THEN
    IF TG_OP = 'INSERT' THEN
      IF NEW.parental_consent_status = 'verified'
         OR NEW.parental_consent_verified_at IS NOT NULL THEN
        RAISE EXCEPTION
          'Guardian consent must be verified through the guardian confirmation process'
          USING ERRCODE = '42501';
      END IF;
    ELSE
      IF NEW.parental_consent_status IS DISTINCT FROM OLD.parental_consent_status
         AND NEW.parental_consent_status NOT IN (
           'pending_verification',
           'not_required'
         ) THEN
        RAISE EXCEPTION 'Users cannot self-verify guardian consent'
          USING ERRCODE = '42501';
      END IF;

      IF NEW.parental_consent_verified_at IS DISTINCT FROM OLD.parental_consent_verified_at
         AND NEW.parental_consent_verified_at IS NOT NULL THEN
        RAISE EXCEPTION
          'Guardian consent verification timestamp is server-managed'
          USING ERRCODE = '42501';
      END IF;

      IF NEW.parent_guardian_email IS DISTINCT FROM OLD.parent_guardian_email THEN
        NEW.parental_consent_status := 'pending_verification';
        NEW.parental_consent_verified_at := NULL;
        NEW.parental_consent_requested_at := pg_catalog.now();
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_guardian_consent_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_guard_guardian_consent_v1
  ON public.user_profiles;
CREATE TRIGGER vyom_guard_guardian_consent_v1
  BEFORE INSERT OR UPDATE OF
    parent_guardian_email,
    parental_consent_status,
    parental_consent_verified_at
  ON public.user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_guardian_consent_v1();

DO $$
DECLARE
  v_def text;
  v_new text;
BEGIN
  SELECT pg_get_functiondef(
    'public.verify_my_dob_v2(date,text)'::regprocedure
  )
  INTO v_def;

  v_new := replace(
    v_def,
    'IF v_age BETWEEN 12 AND 17 THEN',
    'IF v_age BETWEEN 12 AND 17 THEN
    PERFORM pg_catalog.set_config(''vyom.guardian_consent_bypass'', ''true'', true);'
  );

  IF v_new = v_def THEN
    RAISE EXCEPTION
      'Could not add trusted guardian-consent bypass to verify_my_dob_v2';
  END IF;

  EXECUTE v_new;
END
$$;

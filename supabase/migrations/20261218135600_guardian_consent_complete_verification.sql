BEGIN;

ALTER TABLE public.guardian_consent_challenges
  DROP CONSTRAINT IF EXISTS guardian_consent_challenges_status_check;
ALTER TABLE public.guardian_consent_challenges
  ADD CONSTRAINT guardian_consent_challenges_status_check
  CHECK (status IN ('pending', 'verified', 'declined', 'expired', 'revoked'));

CREATE OR REPLACE FUNCTION private.vyom_invalidate_guardian_challenges_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'UPDATE'
     AND NEW.parent_guardian_email IS DISTINCT FROM OLD.parent_guardian_email THEN
    UPDATE public.guardian_consent_challenges
    SET status = 'expired',
        used_at = pg_catalog.now()
    WHERE user_id = NEW.user_id
      AND status = 'pending';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_invalidate_guardian_challenges_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_invalidate_guardian_challenges_v1
  ON public.user_profiles;
CREATE TRIGGER vyom_invalidate_guardian_challenges_v1
AFTER UPDATE OF parent_guardian_email
ON public.user_profiles
FOR EACH ROW
EXECUTE FUNCTION private.vyom_invalidate_guardian_challenges_v1();

NOTIFY pgrst, 'reload schema';
COMMIT;

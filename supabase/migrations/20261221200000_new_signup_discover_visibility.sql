-- Ensure newly signed-up adult users are immediately discoverable to existing
-- users in get_discoverable_profiles_v1 without leaking teen accounts or
-- overriding later manual privacy toggles.

CREATE OR REPLACE FUNCTION private.vyom_sync_new_adult_discover_visibility_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_dob_text text;
  v_dob date;
  v_age integer;
  v_newly_eligible boolean := false;
BEGIN
  v_dob_text := pg_catalog.btrim(COALESCE(NEW.date_of_birth_private::text, ''));
  IF v_dob_text !~ '^\d{4}-\d{2}-\d{2}' THEN
    RETURN NEW;
  END IF;
  v_dob := pg_catalog.left(v_dob_text, 10)::date;

  v_age := pg_catalog.date_part('year', pg_catalog.age(pg_catalog.current_date, v_dob))::integer;

  IF NEW.age_tier = 'adult_18_plus'
     AND NEW.account_eligibility = 'eligible_adult'
     AND v_age >= 18 THEN
    v_newly_eligible := (TG_OP = 'INSERT')
      OR (OLD.account_eligibility IS DISTINCT FROM 'eligible_adult')
      OR (COALESCE(OLD.onboarding_completed, false) = false AND COALESCE(NEW.onboarding_completed, false) = true);

    UPDATE public.profiles p
    SET
      age = v_age,
      is_private = CASE WHEN v_newly_eligible THEN false ELSE p.is_private END,
      is_incognito = CASE WHEN v_newly_eligible THEN false ELSE p.is_incognito END,
      profile_field_sources = COALESCE(p.profile_field_sources, '{}'::jsonb)
        || pg_catalog.jsonb_build_object('age', 'USER PROVIDED')
        || CASE
             WHEN NULLIF(pg_catalog.btrim(COALESCE(p.first_name, '')), '') IS NOT NULL
                  AND NOT (COALESCE(p.profile_field_sources, '{}'::jsonb) ? 'first_name')
               THEN pg_catalog.jsonb_build_object('first_name', 'USER PROVIDED')
             ELSE '{}'::jsonb
           END
        || CASE
             WHEN COALESCE(pg_catalog.array_length(p.avatar_urls, 1), 0) > 0
                  AND NOT (COALESCE(p.profile_field_sources, '{}'::jsonb) ? 'avatar_urls')
               THEN pg_catalog.jsonb_build_object('avatar_urls', 'USER PROVIDED')
             ELSE '{}'::jsonb
           END,
      updated_at = pg_catalog.now()
    WHERE p.id = NEW.user_id;
  ELSIF NEW.age_tier = 'teen_13_17' THEN
    -- Teen Mode must remain private and excluded from adult dating discovery.
    UPDATE public.profiles p
    SET
      age = v_age,
      is_private = true,
      updated_at = pg_catalog.now()
    WHERE p.id = NEW.user_id;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_vyom_sync_new_adult_discover_visibility
  ON public.user_profiles;

CREATE TRIGGER trg_vyom_sync_new_adult_discover_visibility
  AFTER INSERT OR UPDATE OF age_tier, account_eligibility, onboarding_completed, date_of_birth_private
  ON public.user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_sync_new_adult_discover_visibility_v1();

NOTIFY pgrst, 'reload schema';

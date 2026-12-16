-- Unique @username per VYOM user on public.profiles
-- Safe, idempotent migration: preserves barg_username, backfills missing/duplicate usernames,
-- enforces case-insensitive uniqueness, and updates check_username_available_v1.

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS username text;

-- Backfill unique normalized usernames for existing profiles that do not yet have one.
DO $$
DECLARE
  r record;
  v_base text;
  v_candidate text;
  v_suffix integer;
BEGIN
  FOR r IN
    SELECT id, username, barg_username, full_name, first_name, email
    FROM public.profiles
    ORDER BY created_at NULLS LAST, id
  LOOP
    v_base := lower(regexp_replace(
      COALESCE(
        NULLIF(btrim(r.username), ''),
        NULLIF(btrim(r.barg_username), ''),
        NULLIF(split_part(COALESCE(r.email, ''), '@', 1), ''),
        NULLIF(btrim(r.first_name), ''),
        NULLIF(btrim(r.full_name), ''),
        'vyom'
      ),
      '[^a-z0-9._]+',
      '',
      'g'
    ));
    IF char_length(v_base) < 3 THEN
      v_base := 'vyom_' || substr(replace(r.id::text, '-', ''), 1, 6);
    END IF;
    v_base := left(v_base, 24);
    v_candidate := v_base;
    v_suffix := 0;

    WHILE EXISTS (
      SELECT 1
      FROM public.profiles p
      WHERE p.id <> r.id
        AND p.username IS NOT NULL
        AND lower(p.username) = v_candidate
    ) LOOP
      v_suffix := v_suffix + 1;
      v_candidate := left(v_base, 20) || '_' || v_suffix::text;
    END LOOP;

    IF r.username IS DISTINCT FROM v_candidate THEN
      UPDATE public.profiles
      SET username = v_candidate
      WHERE id = r.id;
    END IF;
  END LOOP;
END;
$$;

ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_username_format_check;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_username_format_check
  CHECK (
    username IS NULL
    OR username ~ '^[a-z0-9._]{3,30}$'
  );

CREATE UNIQUE INDEX IF NOT EXISTS profiles_username_lower_uidx
  ON public.profiles (lower(username))
  WHERE username IS NOT NULL AND btrim(username) <> '';

CREATE INDEX IF NOT EXISTS profiles_username_trgm_idx
  ON public.profiles (lower(username));

CREATE OR REPLACE FUNCTION public.check_username_available_v1(p_username text)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_clean text := lower(regexp_replace(btrim(COALESCE(p_username, '')), '^@+', ''));
  v_uid uuid := auth.uid();
BEGIN
  IF v_clean !~ '^[a-z0-9._]{3,30}$' THEN
    RETURN false;
  END IF;
  IF v_clean IN ('admin', 'vyom', 'user', 'test', 'support', 'root', 'helpdesk') THEN
    RETURN false;
  END IF;

  RETURN NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE (v_uid IS NULL OR p.id <> v_uid)
      AND (
        lower(COALESCE(p.username, '')) = v_clean
        OR lower(COALESCE(p.barg_username, '')) = v_clean
      )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.check_username_available_v1(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.check_username_available_v1(text) TO authenticated;

NOTIFY pgrst, 'reload schema';

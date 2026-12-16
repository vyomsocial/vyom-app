CREATE TABLE public.turn_credential_rotation_control (
  id boolean PRIMARY KEY DEFAULT true CHECK (id),
  lease_id uuid,
  lease_expires_at timestamptz NOT NULL DEFAULT '-infinity',
  last_attempted_at timestamptz,
  last_success_at timestamptz,
  last_failure_at timestamptz,
  consecutive_failures integer NOT NULL DEFAULT 0 CHECK (consecutive_failures >= 0),
  last_error_code text,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

INSERT INTO public.turn_credential_rotation_control (id)
VALUES (true)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.turn_credential_rotation_control ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.turn_credential_rotation_control FROM anon, authenticated;
GRANT SELECT, UPDATE ON TABLE public.turn_credential_rotation_control TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_acquire_turn_rotation_lease_v1(
  p_lease_id uuid,
  p_lease_seconds integer DEFAULT 180
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF p_lease_id IS NULL THEN
    RETURN false;
  END IF;

  UPDATE public.turn_credential_rotation_control
  SET lease_id = p_lease_id,
      lease_expires_at = pg_catalog.now() +
        pg_catalog.make_interval(secs => LEAST(GREATEST(p_lease_seconds, 60), 300)),
      last_attempted_at = pg_catalog.now(),
      updated_at = pg_catalog.now()
  WHERE id = true
    AND (lease_id IS NULL OR lease_expires_at <= pg_catalog.now());
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_record_turn_rotation_result_v1(
  p_lease_id uuid,
  p_succeeded boolean,
  p_error_code text DEFAULT NULL
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.turn_credential_rotation_control
  SET last_success_at = CASE
        WHEN p_succeeded THEN pg_catalog.now()
        ELSE last_success_at
      END,
      last_failure_at = CASE
        WHEN p_succeeded THEN last_failure_at
        ELSE pg_catalog.now()
      END,
      consecutive_failures = CASE
        WHEN p_succeeded THEN 0
        ELSE consecutive_failures + 1
      END,
      last_error_code = CASE
        WHEN p_succeeded THEN NULL
        WHEN p_error_code IN ('metered_api_error', 'invalid_response',
          'cache_write_failed', 'configuration_error') THEN p_error_code
        ELSE 'unknown'
      END,
      updated_at = pg_catalog.now()
  WHERE id = true AND lease_id = p_lease_id;
  RETURN FOUND;
END;
$$;

CREATE OR REPLACE FUNCTION public.vyom_release_turn_rotation_lease_v1(p_lease_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.turn_credential_rotation_control
  SET lease_id = NULL,
      lease_expires_at = '-infinity',
      updated_at = pg_catalog.now()
  WHERE id = true AND lease_id = p_lease_id;
  RETURN FOUND;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_acquire_turn_rotation_lease_v1(uuid, integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_acquire_turn_rotation_lease_v1(uuid, integer)
  TO service_role;
REVOKE ALL ON FUNCTION public.vyom_record_turn_rotation_result_v1(uuid, boolean, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_record_turn_rotation_result_v1(uuid, boolean, text)
  TO service_role;
REVOKE ALL ON FUNCTION public.vyom_release_turn_rotation_lease_v1(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_release_turn_rotation_lease_v1(uuid)
  TO service_role;

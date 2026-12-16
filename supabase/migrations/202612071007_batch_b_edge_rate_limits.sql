-- Batch B: Server-side per-user Edge Function rate limiting
-- Finding covered: EDGE-01

BEGIN;

CREATE TABLE IF NOT EXISTS public.edge_rate_limits (
  user_id uuid NOT NULL,
  endpoint text NOT NULL,
  window_start timestamptz NOT NULL,
  request_count integer NOT NULL DEFAULT 1,
  PRIMARY KEY (user_id, endpoint, window_start)
);

ALTER TABLE public.edge_rate_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.edge_rate_limits FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.edge_rate_limits TO service_role;

CREATE OR REPLACE FUNCTION public.vyom_check_edge_rate_limit_v1(
  p_user_id uuid,
  p_endpoint text,
  p_window_seconds integer,
  p_max_requests integer
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_window_epoch bigint;
  v_window_start timestamptz;
  v_count integer;
BEGIN
  IF p_user_id IS NULL
     OR length(btrim(COALESCE(p_endpoint, ''))) = 0
     OR p_window_seconds IS NULL OR p_window_seconds < 1
     OR p_max_requests IS NULL OR p_max_requests < 1 THEN
    RETURN false;
  END IF;

  v_window_epoch := floor(extract(epoch FROM pg_catalog.now()) / p_window_seconds)::bigint * p_window_seconds;
  v_window_start := to_timestamp(v_window_epoch);

  INSERT INTO public.edge_rate_limits (user_id, endpoint, window_start, request_count)
  VALUES (p_user_id, p_endpoint, v_window_start, 1)
  ON CONFLICT (user_id, endpoint, window_start)
  DO UPDATE SET request_count = public.edge_rate_limits.request_count + 1
  RETURNING request_count INTO v_count;

  -- Opportunistic cleanup of expired windows for this user/endpoint
  DELETE FROM public.edge_rate_limits
  WHERE user_id = p_user_id
    AND endpoint = p_endpoint
    AND window_start < v_window_start - make_interval(secs => p_window_seconds * 2);

  RETURN v_count <= p_max_requests;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_check_edge_rate_limit_v1(uuid, text, integer, integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_check_edge_rate_limit_v1(uuid, text, integer, integer)
  TO service_role;

COMMIT;

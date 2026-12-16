CREATE TABLE public.turn_credential_cache (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  usable_at timestamptz NOT NULL,
  expires_at timestamptz NOT NULL,
  ice_servers jsonb NOT NULL
    CHECK (jsonb_typeof(ice_servers) = 'array'),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT turn_credential_cache_valid_window
    CHECK (expires_at > usable_at)
);

CREATE INDEX turn_credential_cache_window_idx
  ON public.turn_credential_cache (usable_at DESC, expires_at DESC);

ALTER TABLE public.turn_credential_cache ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.turn_credential_cache FROM anon, authenticated;
GRANT SELECT, INSERT, DELETE ON TABLE public.turn_credential_cache TO service_role;

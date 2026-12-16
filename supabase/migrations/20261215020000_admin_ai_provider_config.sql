-- Server-side Admin-controlled VYOM AI Provider & API Key configuration.
-- Strictly restricted to service_role (never readable by mobile clients).

CREATE TABLE IF NOT EXISTS public.admin_ai_provider_config (
  id text PRIMARY KEY DEFAULT 'active',
  provider text NOT NULL DEFAULT 'gemini' CHECK (
    provider IN ('gemini', 'openai', 'openrouter', 'groq', 'anthropic', 'custom_openai')
  ),
  model text NOT NULL DEFAULT 'gemini-2.0-flash',
  base_url text NOT NULL DEFAULT '',
  api_key text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.admin_ai_provider_config ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.admin_ai_provider_config FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.admin_ai_provider_config TO service_role;

INSERT INTO public.admin_ai_provider_config (id, provider, model, base_url, api_key)
VALUES ('active', 'gemini', 'gemini-2.0-flash', '', '')
ON CONFLICT (id) DO NOTHING;

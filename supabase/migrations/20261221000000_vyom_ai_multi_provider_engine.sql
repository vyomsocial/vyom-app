-- VYOM AI — Smart Multi-Provider Engine, Key-Slot Rotation & Cost Safeguards
-- Strictly server-side: raw API keys are NEVER stored in the database.
-- All management tables are locked down to service_role via RLS.

BEGIN;

-- 1. Extend admin_ai_provider_config for multi-provider smart routing & cost controls
-- Clear any legacy raw api_key values previously stored in DB.
UPDATE public.admin_ai_provider_config
SET api_key = ''
WHERE api_key <> '';

ALTER TABLE public.admin_ai_provider_config
  ADD COLUMN IF NOT EXISTS routing_mode text NOT NULL DEFAULT 'smart'
    CHECK (routing_mode IN ('smart', 'gemini_preferred', 'openai_preferred', 'auto_fallback')),
  ADD COLUMN IF NOT EXISTS gemini_model text NOT NULL DEFAULT 'gemini-2.5-flash',
  ADD COLUMN IF NOT EXISTS openai_model text NOT NULL DEFAULT 'gpt-4o-mini',
  ADD COLUMN IF NOT EXISTS gemini_enabled boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS openai_enabled boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS emergency_disable_gemini boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS emergency_disable_openai boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS auto_rotation_enabled boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS rotation_interval_minutes integer NOT NULL DEFAULT 360
    CHECK (rotation_interval_minutes >= 5 AND rotation_interval_minutes <= 10080),
  ADD COLUMN IF NOT EXISTS max_input_tokens integer NOT NULL DEFAULT 1500
    CHECK (max_input_tokens >= 100 AND max_input_tokens <= 16000),
  ADD COLUMN IF NOT EXISTS max_output_tokens integer NOT NULL DEFAULT 400
    CHECK (max_output_tokens >= 50 AND max_output_tokens <= 4000),
  ADD COLUMN IF NOT EXISTS request_timeout_ms integer NOT NULL DEFAULT 15000
    CHECK (request_timeout_ms >= 2000 AND request_timeout_ms <= 60000),
  ADD COLUMN IF NOT EXISTS global_daily_budget_usd numeric(10, 4) NOT NULL DEFAULT 25.0000
    CHECK (global_daily_budget_usd >= 0),
  ADD COLUMN IF NOT EXISTS global_monthly_budget_usd numeric(10, 4) NOT NULL DEFAULT 500.0000
    CHECK (global_monthly_budget_usd >= 0),
  ADD COLUMN IF NOT EXISTS gemini_daily_budget_usd numeric(10, 4) NOT NULL DEFAULT 15.0000
    CHECK (gemini_daily_budget_usd >= 0),
  ADD COLUMN IF NOT EXISTS openai_daily_budget_usd numeric(10, 4) NOT NULL DEFAULT 15.0000
    CHECK (openai_daily_budget_usd >= 0),
  ADD COLUMN IF NOT EXISTS per_user_daily_limit_free integer NOT NULL DEFAULT 15
    CHECK (per_user_daily_limit_free >= 0),
  ADD COLUMN IF NOT EXISTS per_user_daily_limit_plus integer NOT NULL DEFAULT 60
    CHECK (per_user_daily_limit_plus >= 0),
  ADD COLUMN IF NOT EXISTS per_user_daily_limit_pro integer NOT NULL DEFAULT 150
    CHECK (per_user_daily_limit_pro >= 0),
  ADD COLUMN IF NOT EXISTS per_user_daily_limit_elite integer NOT NULL DEFAULT 500
    CHECK (per_user_daily_limit_elite >= 0),
  ADD COLUMN IF NOT EXISTS per_user_monthly_limit_free integer NOT NULL DEFAULT 200
    CHECK (per_user_monthly_limit_free >= 0),
  ADD COLUMN IF NOT EXISTS per_user_monthly_limit_plus integer NOT NULL DEFAULT 1000
    CHECK (per_user_monthly_limit_plus >= 0),
  ADD COLUMN IF NOT EXISTS per_user_monthly_limit_pro integer NOT NULL DEFAULT 3000
    CHECK (per_user_monthly_limit_pro >= 0),
  ADD COLUMN IF NOT EXISTS per_user_monthly_limit_elite integer NOT NULL DEFAULT 10000
    CHECK (per_user_monthly_limit_elite >= 0);

-- 2. Provider Health & Circuit Breaker State
CREATE TABLE IF NOT EXISTS public.ai_provider_health (
  provider text PRIMARY KEY CHECK (provider IN ('gemini', 'openai')),
  circuit_state text NOT NULL DEFAULT 'closed'
    CHECK (circuit_state IN ('closed', 'open', 'half_open')),
  consecutive_failures integer NOT NULL DEFAULT 0,
  circuit_opened_at timestamptz,
  cooldown_until timestamptz,
  active_slot_id text NOT NULL DEFAULT 'slot_1',
  avg_latency_ms integer NOT NULL DEFAULT 0,
  error_rate_pct numeric(5, 2) NOT NULL DEFAULT 0,
  last_error_code text,
  last_success_at timestamptz,
  last_health_check_at timestamptz,
  last_health_check_ok boolean,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.ai_provider_health ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ai_provider_health FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.ai_provider_health TO service_role;

INSERT INTO public.ai_provider_health (provider, active_slot_id)
VALUES ('gemini', 'slot_1'), ('openai', 'slot_1')
ON CONFLICT (provider) DO NOTHING;

-- 3. Key-Slot Metadata (NEVER stores raw keys — only secret env var names & status)
CREATE TABLE IF NOT EXISTS public.ai_key_slots (
  provider text NOT NULL CHECK (provider IN ('gemini', 'openai')),
  slot_id text NOT NULL CHECK (slot_id IN ('slot_1', 'slot_2', 'slot_3')),
  secret_name text NOT NULL,
  status text NOT NULL DEFAULT 'standby'
    CHECK (status IN ('active', 'standby', 'quarantined', 'invalid', 'unconfigured')),
  is_active boolean NOT NULL DEFAULT false,
  consecutive_failures integer NOT NULL DEFAULT 0,
  quarantined_until timestamptz,
  last_error_code text,
  last_validated_at timestamptz,
  last_used_at timestamptz,
  last_rotated_at timestamptz,
  total_requests bigint NOT NULL DEFAULT 0,
  total_failures bigint NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (provider, slot_id)
);

ALTER TABLE public.ai_key_slots ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ai_key_slots FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.ai_key_slots TO service_role;

INSERT INTO public.ai_key_slots (provider, slot_id, secret_name, status, is_active)
VALUES
  ('gemini', 'slot_1', 'GEMINI_API_KEY', 'active', true),
  ('gemini', 'slot_2', 'GEMINI_API_KEY_2', 'standby', false),
  ('gemini', 'slot_3', 'GEMINI_API_KEY_3', 'standby', false),
  ('openai', 'slot_1', 'OPENAI_API_KEY', 'active', true),
  ('openai', 'slot_2', 'OPENAI_API_KEY_2', 'standby', false),
  ('openai', 'slot_3', 'OPENAI_API_KEY_3', 'standby', false)
ON CONFLICT (provider, slot_id) DO NOTHING;

-- 4. Distributed Lock Table for Concurrent Key-Slot Rotations
CREATE TABLE IF NOT EXISTS public.ai_rotation_locks (
  lock_name text PRIMARY KEY,
  locked_by text NOT NULL,
  locked_until timestamptz NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

ALTER TABLE public.ai_rotation_locks ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ai_rotation_locks FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.ai_rotation_locks TO service_role;

-- 5. AI Request Telemetry & Cost Logs (NO raw prompts or PII)
CREATE TABLE IF NOT EXISTS public.ai_request_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  request_id text,
  task_category text NOT NULL DEFAULT 'general',
  provider text NOT NULL CHECK (provider IN ('gemini', 'openai', 'none')),
  model text NOT NULL DEFAULT '',
  key_slot_id text,
  status text NOT NULL CHECK (
    status IN ('success', 'failed', 'rate_limited', 'budget_exceeded', 'duplicate', 'unavailable')
  ),
  error_code text,
  fallback_used boolean NOT NULL DEFAULT false,
  fallback_from_provider text,
  latency_ms integer NOT NULL DEFAULT 0,
  input_tokens integer NOT NULL DEFAULT 0,
  output_tokens integer NOT NULL DEFAULT 0,
  estimated_cost_usd numeric(12, 6) NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS ai_request_logs_created_at_idx
  ON public.ai_request_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS ai_request_logs_user_created_idx
  ON public.ai_request_logs (user_id, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS ai_request_logs_user_request_id_idx
  ON public.ai_request_logs (user_id, request_id)
  WHERE request_id IS NOT NULL;

ALTER TABLE public.ai_request_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ai_request_logs FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.ai_request_logs TO service_role;

-- 6. AI Rotation & Provider Audit Logs
CREATE TABLE IF NOT EXISTS public.ai_rotation_audit_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_type text NOT NULL CHECK (actor_type IN ('scheduler', 'admin', 'auto_failover')),
  actor_id text,
  provider text NOT NULL CHECK (provider IN ('gemini', 'openai', 'system')),
  action text NOT NULL CHECK (
    action IN (
      'rotate_slot',
      'quarantine_slot',
      'recover_slot',
      'health_check',
      'rollback',
      'emergency_disable',
      'emergency_enable',
      'config_updated'
    )
  ),
  from_slot text,
  to_slot text,
  status text NOT NULL CHECK (status IN ('success', 'failed', 'rolled_back')),
  reason text NOT NULL DEFAULT '',
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS ai_rotation_audit_logs_created_idx
  ON public.ai_rotation_audit_logs (created_at DESC);

ALTER TABLE public.ai_rotation_audit_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.ai_rotation_audit_logs FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.ai_rotation_audit_logs TO service_role;

-- 7. RPC: Acquire Rotation Lock (atomic, expires after TTL)
CREATE OR REPLACE FUNCTION public.vyom_acquire_ai_rotation_lock_v1(
  p_lock_name text,
  p_holder text,
  p_ttl_seconds integer DEFAULT 60
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_now timestamptz := pg_catalog.now();
  v_until timestamptz := v_now + make_interval(secs => GREATEST(5, LEAST(p_ttl_seconds, 600)));
  v_acquired boolean := false;
BEGIN
  IF length(btrim(COALESCE(p_lock_name, ''))) = 0 OR length(btrim(COALESCE(p_holder, ''))) = 0 THEN
    RETURN false;
  END IF;

  INSERT INTO public.ai_rotation_locks (lock_name, locked_by, locked_until, updated_at)
  VALUES (p_lock_name, p_holder, v_until, v_now)
  ON CONFLICT (lock_name) DO UPDATE
    SET locked_by = EXCLUDED.locked_by,
        locked_until = EXCLUDED.locked_until,
        updated_at = v_now
    WHERE public.ai_rotation_locks.locked_until <= v_now
       OR public.ai_rotation_locks.locked_by = EXCLUDED.locked_by;

  SELECT EXISTS (
    SELECT 1 FROM public.ai_rotation_locks
    WHERE lock_name = p_lock_name AND locked_by = p_holder AND locked_until > v_now
  ) INTO v_acquired;

  RETURN v_acquired;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_acquire_ai_rotation_lock_v1(text, text, integer)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_acquire_ai_rotation_lock_v1(text, text, integer)
  TO service_role;

-- 8. RPC: Release Rotation Lock
CREATE OR REPLACE FUNCTION public.vyom_release_ai_rotation_lock_v1(
  p_lock_name text,
  p_holder text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  DELETE FROM public.ai_rotation_locks
  WHERE lock_name = p_lock_name AND locked_by = p_holder;
  RETURN FOUND;
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_release_ai_rotation_lock_v1(text, text)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_release_ai_rotation_lock_v1(text, text)
  TO service_role;

-- 9. RPC: Check Entitlement, User Daily/Monthly Quota, and Global/Provider Spend
CREATE OR REPLACE FUNCTION public.vyom_check_ai_quota_and_budget_v1(
  p_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_tier text := 'free';
  v_is_active boolean := false;
  v_plan text := 'free';
  v_daily_limit integer := 15;
  v_monthly_limit integer := 200;
  v_user_daily_count integer := 0;
  v_user_monthly_count integer := 0;
  v_global_daily_spend numeric := 0;
  v_global_monthly_spend numeric := 0;
  v_gemini_daily_spend numeric := 0;
  v_openai_daily_spend numeric := 0;
  v_cfg record;
  v_day_start timestamptz := date_trunc('day', pg_catalog.now());
  v_month_start timestamptz := date_trunc('month', pg_catalog.now());
BEGIN
  IF p_user_id IS NULL THEN
    RETURN jsonb_build_object('allowed', false, 'reason', 'unauthenticated');
  END IF;

  SELECT
    e.tier,
    (
      e.status IN ('active', 'cancelled', 'grace_period')
      AND (e.expires_at IS NULL OR e.expires_at > pg_catalog.now())
    )
  INTO v_tier, v_is_active
  FROM public.user_entitlements e
  WHERE e.user_id = p_user_id;

  IF NOT FOUND OR NOT v_is_active THEN
    v_plan := 'free';
  ELSIF v_tier IN ('velvet_black', 'elite') THEN
    v_plan := 'elite';
  ELSIF v_tier IN ('gold', 'pro') THEN
    v_plan := 'pro';
  ELSIF v_tier IN ('silver', 'premium', 'plus') THEN
    v_plan := 'plus';
  ELSE
    v_plan := 'free';
  END IF;

  SELECT * INTO v_cfg
  FROM public.admin_ai_provider_config
  WHERE id = 'active';

  IF FOUND THEN
    v_daily_limit := CASE v_plan
      WHEN 'elite' THEN v_cfg.per_user_daily_limit_elite
      WHEN 'pro' THEN v_cfg.per_user_daily_limit_pro
      WHEN 'plus' THEN v_cfg.per_user_daily_limit_plus
      ELSE v_cfg.per_user_daily_limit_free
    END;
    v_monthly_limit := CASE v_plan
      WHEN 'elite' THEN v_cfg.per_user_monthly_limit_elite
      WHEN 'pro' THEN v_cfg.per_user_monthly_limit_pro
      WHEN 'plus' THEN v_cfg.per_user_monthly_limit_plus
      ELSE v_cfg.per_user_monthly_limit_free
    END;
  END IF;

  SELECT
    COUNT(*) FILTER (WHERE created_at >= v_day_start AND status = 'success'),
    COUNT(*) FILTER (WHERE created_at >= v_month_start AND status = 'success')
  INTO v_user_daily_count, v_user_monthly_count
  FROM public.ai_request_logs
  WHERE user_id = p_user_id AND created_at >= v_month_start;

  SELECT
    COALESCE(SUM(estimated_cost_usd) FILTER (WHERE created_at >= v_day_start), 0),
    COALESCE(SUM(estimated_cost_usd), 0),
    COALESCE(SUM(estimated_cost_usd) FILTER (WHERE created_at >= v_day_start AND provider = 'gemini'), 0),
    COALESCE(SUM(estimated_cost_usd) FILTER (WHERE created_at >= v_day_start AND provider = 'openai'), 0)
  INTO v_global_daily_spend, v_global_monthly_spend, v_gemini_daily_spend, v_openai_daily_spend
  FROM public.ai_request_logs
  WHERE created_at >= v_month_start AND status = 'success';

  RETURN jsonb_build_object(
    'allowed', (
      v_user_daily_count < v_daily_limit
      AND v_user_monthly_count < v_monthly_limit
      AND (v_cfg.global_daily_budget_usd IS NULL OR v_global_daily_spend < v_cfg.global_daily_budget_usd)
      AND (v_cfg.global_monthly_budget_usd IS NULL OR v_global_monthly_spend < v_cfg.global_monthly_budget_usd)
    ),
    'plan', v_plan,
    'user_daily_count', v_user_daily_count,
    'user_daily_limit', v_daily_limit,
    'user_monthly_count', v_user_monthly_count,
    'user_monthly_limit', v_monthly_limit,
    'global_daily_spend_usd', v_global_daily_spend,
    'global_monthly_spend_usd', v_global_monthly_spend,
    'gemini_daily_spend_usd', v_gemini_daily_spend,
    'openai_daily_spend_usd', v_openai_daily_spend,
    'gemini_budget_exceeded', (v_cfg.gemini_daily_budget_usd IS NOT NULL AND v_gemini_daily_spend >= v_cfg.gemini_daily_budget_usd),
    'openai_budget_exceeded', (v_cfg.openai_daily_budget_usd IS NOT NULL AND v_openai_daily_spend >= v_cfg.openai_daily_budget_usd)
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_check_ai_quota_and_budget_v1(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.vyom_check_ai_quota_and_budget_v1(uuid)
  TO service_role;

NOTIFY pgrst, 'reload schema';

COMMIT;

-- Phase 1: Admin Command Center Analytics, 360 User Dossier, Device Telemetry,
-- and Extended Live App Remote Config

-- 1) Optional marital & financial profile fields on public.user_profiles
ALTER TABLE public.user_profiles
  ADD COLUMN IF NOT EXISTS marital_status text,
  ADD COLUMN IF NOT EXISTS income_bracket text;

-- 2) Device & session telemetry table
CREATE TABLE IF NOT EXISTS public.user_device_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  device_model text NOT NULL DEFAULT 'Unknown',
  os_name text NOT NULL DEFAULT 'Android',
  os_version text,
  app_version text,
  timezone_name text,
  locale text,
  last_seen_at timestamptz NOT NULL DEFAULT now(),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, device_model, os_name)
);

CREATE INDEX IF NOT EXISTS idx_user_device_sessions_last_seen
  ON public.user_device_sessions (last_seen_at DESC);

ALTER TABLE public.user_device_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_device_sessions_upsert_own ON public.user_device_sessions;
CREATE POLICY user_device_sessions_upsert_own
  ON public.user_device_sessions
  FOR ALL
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

-- 3) Seed extended live app control & customization keys in app_remote_config
INSERT INTO public.app_remote_config (key, enabled, value_text, description)
VALUES
  ('vibe_enabled', true, '', 'Enable Vibe Reels & short video feed'),
  ('community_enabled', true, '', 'Enable Community Circles & posts'),
  ('calls_enabled', true, '', 'Enable Voice & Video calling'),
  ('announcement_banner', false, '', 'Global top announcement banner text in app'),
  ('min_app_version', false, '1.0.3', 'Minimum supported app version for update prompt'),
  ('accent_color_hex', true, '#6366F1', 'Primary brand accent hex override')
ON CONFLICT (key) DO NOTHING;

-- 4) Helper: check if caller is an app admin (service_role or JWT app_metadata.role = admin)
CREATE OR REPLACE FUNCTION public.vyom_is_admin_v1()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    auth.role() = 'service_role'
    OR ((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin'),
    false
  );
$$;

-- 5) Multi-window Admin Analytics RPC (today, yesterday, 7d, 30d, 90d, 6m, 1y)
CREATE OR REPLACE FUNCTION public.admin_get_analytics_v1(p_window text DEFAULT '7d')
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_start timestamptz;
  v_end timestamptz := now();
  v_new_users bigint := 0;
  v_active_users bigint := 0;
  v_verified_users bigint := 0;
  v_total_users bigint := 0;
  v_messages_count bigint := 0;
  v_calls_count bigint := 0;
  v_posts_count bigint := 0;
  v_paid_users bigint := 0;
  v_growth jsonb := '[]'::jsonb;
  v_locations jsonb := '[]'::jsonb;
  v_devices jsonb := '[]'::jsonb;
  v_demographics jsonb := '{}'::jsonb;
BEGIN
  IF NOT public.vyom_is_admin_v1() THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  CASE lower(coalesce(p_window, '7d'))
    WHEN 'today' THEN
      v_start := date_trunc('day', now());
    WHEN 'yesterday' THEN
      v_start := date_trunc('day', now() - interval '1 day');
      v_end := date_trunc('day', now());
    WHEN '7d' THEN
      v_start := now() - interval '7 days';
    WHEN '30d' THEN
      v_start := now() - interval '30 days';
    WHEN '90d' THEN
      v_start := now() - interval '90 days';
    WHEN '6m' THEN
      v_start := now() - interval '6 months';
    WHEN '1y' THEN
      v_start := now() - interval '1 year';
    ELSE
      v_start := now() - interval '7 days';
  END CASE;

  SELECT count(*) INTO v_total_users FROM public.profiles;
  SELECT count(*) INTO v_new_users
  FROM public.profiles p
  WHERE p.created_at >= v_start AND p.created_at <= v_end;

  SELECT count(*) INTO v_active_users
  FROM public.profiles p
  WHERE p.last_active_at >= v_start AND p.last_active_at <= v_end;

  SELECT count(*) INTO v_verified_users
  FROM public.profiles p
  WHERE COALESCE(p.is_verified, false) = true;

  SELECT count(*) INTO v_messages_count
  FROM public.messages m
  WHERE m.created_at >= v_start AND m.created_at <= v_end;

  SELECT count(*) INTO v_calls_count
  FROM public.calls c
  WHERE c.created_at >= v_start AND c.created_at <= v_end;

  SELECT count(*) INTO v_posts_count
  FROM public.community_posts cp
  WHERE cp.created_at >= v_start AND cp.created_at <= v_end;

  SELECT count(*) INTO v_paid_users
  FROM public.user_entitlements ue
  WHERE ue.tier IN ('plus', 'elite') AND ue.status = 'active';

  SELECT COALESCE(jsonb_agg(row_to_json(t) ORDER BY t.bucket), '[]'::jsonb)
  INTO v_growth
  FROM (
    SELECT
      to_char(date_trunc('day', p.created_at), 'YYYY-MM-DD') AS bucket,
      count(*) AS signups
    FROM public.profiles p
    WHERE p.created_at >= v_start AND p.created_at <= v_end
    GROUP BY date_trunc('day', p.created_at)
  ) t;

  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
  INTO v_locations
  FROM (
    SELECT
      COALESCE(NULLIF(btrim(p.city), ''), NULLIF(btrim(p.location), ''), 'Unknown') AS location,
      count(*) AS users
    FROM public.profiles p
    WHERE p.created_at >= v_start AND p.created_at <= v_end
    GROUP BY 1
    ORDER BY users DESC
    LIMIT 12
  ) t;

  SELECT COALESCE(jsonb_agg(row_to_json(t)), '[]'::jsonb)
  INTO v_devices
  FROM (
    SELECT
      uds.os_name,
      uds.device_model,
      COALESCE(uds.app_version, 'unknown') AS app_version,
      count(*) AS sessions
    FROM public.user_device_sessions uds
    WHERE uds.last_seen_at >= v_start AND uds.last_seen_at <= v_end
    GROUP BY 1, 2, 3
    ORDER BY sessions DESC
    LIMIT 12
  ) t;

  v_demographics := jsonb_build_object(
    'gender', (
      SELECT COALESCE(jsonb_agg(row_to_json(g)), '[]'::jsonb)
      FROM (
        SELECT COALESCE(NULLIF(btrim(gender), ''), 'Unspecified') AS label, count(*) AS count
        FROM public.profiles
        GROUP BY 1
        ORDER BY count DESC
      ) g
    ),
    'marital_status', (
      SELECT COALESCE(jsonb_agg(row_to_json(m)), '[]'::jsonb)
      FROM (
        SELECT COALESCE(NULLIF(btrim(marital_status), ''), 'Unspecified') AS label, count(*) AS count
        FROM public.user_profiles
        GROUP BY 1
        ORDER BY count DESC
      ) m
    ),
    'income_bracket', (
      SELECT COALESCE(jsonb_agg(row_to_json(f)), '[]'::jsonb)
      FROM (
        SELECT COALESCE(NULLIF(btrim(income_bracket), ''), 'Unspecified') AS label, count(*) AS count
        FROM public.user_profiles
        GROUP BY 1
        ORDER BY count DESC
      ) f
    )
  );

  RETURN jsonb_build_object(
    'window', lower(coalesce(p_window, '7d')),
    'start_at', v_start,
    'end_at', v_end,
    'kpis', jsonb_build_object(
      'total_users', v_total_users,
      'new_users', v_new_users,
      'active_users', v_active_users,
      'verified_users', v_verified_users,
      'messages', v_messages_count,
      'calls', v_calls_count,
      'posts', v_posts_count,
      'paid_users', v_paid_users
    ),
    'growth', v_growth,
    'locations', v_locations,
    'devices', v_devices,
    'demographics', v_demographics
  );
END;
$$;

-- 6) Full 360 User Dossier RPC
CREATE OR REPLACE FUNCTION public.admin_get_user_full_dossier_v1(p_user_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_profile jsonb;
  v_user_profile jsonb;
  v_rel_prefs jsonb;
  v_entitlement jsonb;
  v_devices jsonb;
  v_activity jsonb;
BEGIN
  IF NOT public.vyom_is_admin_v1() THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  SELECT to_jsonb(p) INTO v_profile FROM public.profiles p WHERE p.id = p_user_id;
  SELECT to_jsonb(up) INTO v_user_profile FROM public.user_profiles up WHERE up.user_id = p_user_id;
  SELECT to_jsonb(rp) INTO v_rel_prefs FROM public.relationship_preferences rp WHERE rp.user_id = p_user_id;
  SELECT to_jsonb(ue) INTO v_entitlement FROM public.user_entitlements ue WHERE ue.user_id = p_user_id;

  SELECT COALESCE(jsonb_agg(to_jsonb(d) ORDER BY d.last_seen_at DESC), '[]'::jsonb)
  INTO v_devices
  FROM public.user_device_sessions d
  WHERE d.user_id = p_user_id;

  v_activity := jsonb_build_object(
    'followers', (SELECT count(*) FROM public.user_follows WHERE target_id = p_user_id::text),
    'following', (SELECT count(*) FROM public.user_follows WHERE follower_id = p_user_id),
    'messages_sent', (SELECT count(*) FROM public.messages WHERE sender_id = p_user_id),
    'community_posts', (SELECT count(*) FROM public.community_posts WHERE author_id = p_user_id),
    'calls_made_or_received', (SELECT count(*) FROM public.calls WHERE caller_id = p_user_id OR receiver_id = p_user_id),
    'support_tickets', (SELECT count(*) FROM public.support_tickets WHERE user_id = p_user_id),
    'reports_against', (SELECT count(*) FROM public.user_reports WHERE target_user_id = p_user_id)
  );

  RETURN jsonb_build_object(
    'profile', v_profile,
    'user_profile', v_user_profile,
    'relationship_preferences', v_rel_prefs,
    'entitlement', v_entitlement,
    'devices', v_devices,
    'activity', v_activity
  );
END;
$$;

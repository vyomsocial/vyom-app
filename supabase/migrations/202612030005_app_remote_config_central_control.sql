-- Central App Remote Config & Feature Flags controlled from Admin Panel
CREATE TABLE IF NOT EXISTS public.app_remote_config (
  key text PRIMARY KEY,
  enabled boolean NOT NULL DEFAULT true,
  value_text text NOT NULL DEFAULT '',
  description text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

ALTER TABLE public.app_remote_config ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.app_remote_config FROM PUBLIC;
GRANT SELECT ON TABLE public.app_remote_config TO anon, authenticated;

DROP POLICY IF EXISTS app_remote_config_read_all ON public.app_remote_config;
CREATE POLICY app_remote_config_read_all
  ON public.app_remote_config
  FOR SELECT
  TO anon, authenticated
  USING (true);

INSERT INTO public.app_remote_config (key, enabled, value_text, description)
VALUES
  ('maintenance_mode', false, 'VYOM is undergoing scheduled maintenance. Please check back shortly.', 'Put the entire app in maintenance mode'),
  ('discover_enabled', true, '', 'Enable Discover feed & swiping'),
  ('explore_enabled', true, '', 'Enable Explore nearby & events'),
  ('chats_enabled', true, '', 'Enable 1-on-1 Chats & messaging'),
  ('vyom_ai_enabled', true, '', 'Enable VYOM AI (P01-P20) & Wingman'),
  ('community_enabled', true, '', 'Enable Community Circles, Posts & Polls'),
  ('vibe_enabled', true, '', 'Enable Vibe Reels video feed & uploads'),
  ('date_planner_enabled', true, '', 'Enable Date Planner & Venue Invites'),
  ('secret_crush_enabled', true, '', 'Enable Secret Crush matching'),
  ('verification_enabled', true, '', 'Enable Selfie Identity Verification'),
  ('official_gold_ui_enabled', true, '', 'Enable Official & Premium Gold profile UI')
ON CONFLICT (key) DO NOTHING;

CREATE OR REPLACE FUNCTION public.admin_list_feature_flags()
RETURNS TABLE(
  key text,
  enabled boolean,
  value_text text,
  description text,
  updated_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Authorized admin server credentials required' USING errcode = '42501';
  END IF;
  RETURN QUERY
  SELECT c.key, c.enabled, c.value_text, c.description, c.updated_at
  FROM public.app_remote_config c
  ORDER BY c.key;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_set_feature_flag(
  p_key text,
  p_enabled boolean,
  p_value_text text,
  p_admin_user_id uuid,
  p_request_id uuid,
  p_reason text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_prev_enabled boolean;
  v_prev_text text;
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role'
     OR NOT public.admin_has_permission(p_admin_user_id, 'infrastructure.actions') THEN
    RAISE EXCEPTION 'Authorized admin server credentials required' USING errcode = '42501';
  END IF;
  IF length(btrim(coalesce(p_reason, ''))) < 8 OR length(p_reason) > 500 THEN
    RAISE EXCEPTION 'A valid administrative reason is required' USING errcode = '22023';
  END IF;

  SELECT enabled, value_text INTO v_prev_enabled, v_prev_text
  FROM public.app_remote_config
  WHERE key = p_key
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'not_found', 'request_id', p_request_id);
  END IF;

  UPDATE public.app_remote_config
  SET enabled = p_enabled,
      value_text = coalesce(p_value_text, value_text),
      updated_at = now(),
      updated_by = p_admin_user_id
  WHERE key = p_key;

  INSERT INTO public.admin_audit_logs(
    request_id, admin_user_id, action, previous_state, new_state, result, reason
  )
  VALUES (
    p_request_id,
    p_admin_user_id,
    'feature_flag_updated',
    jsonb_build_object('key', p_key, 'enabled', v_prev_enabled, 'value_text', v_prev_text),
    jsonb_build_object('key', p_key, 'enabled', p_enabled, 'value_text', coalesce(p_value_text, v_prev_text)),
    'success',
    btrim(p_reason)
  );

  RETURN jsonb_build_object('ok', true, 'key', p_key, 'enabled', p_enabled, 'request_id', p_request_id);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_list_feature_flags() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_list_feature_flags() TO service_role;

REVOKE ALL ON FUNCTION public.admin_set_feature_flag(text, boolean, text, uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_feature_flag(text, boolean, text, uuid, uuid, text) TO service_role;

NOTIFY pgrst, 'reload schema';

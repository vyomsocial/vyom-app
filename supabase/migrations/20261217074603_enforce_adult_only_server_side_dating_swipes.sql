CREATE OR REPLACE FUNCTION public.record_swipe(p_target_id uuid, p_action text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_matched boolean := false;
  v_conversation_id text;
  v_a uuid;
  v_b uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE = '28000';
  END IF;

  -- Dating and matchmaking are strictly 18+ on the server, not just hidden in the UI.
  IF NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'Dating and matchmaking features are available only to adults aged 18 or older.'
      USING ERRCODE = '42501';
  END IF;

  IF p_target_id IS NULL OR p_target_id = v_user_id
     OR NOT private.vyom_user_is_adult_v1(p_target_id) THEN
    RAISE EXCEPTION 'Dating profile is unavailable' USING ERRCODE = 'P0002';
  END IF;

  IF p_action IS NULL OR p_action NOT IN ('like', 'pass', 'super_like') THEN
    RAISE EXCEPTION 'Invalid swipe action' USING ERRCODE = '22023';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p
    WHERE p.id = p_target_id
      AND COALESCE(p.is_suspended, false) = false
      AND COALESCE(p.is_incognito, false) = false
  ) THEN
    RAISE EXCEPTION 'Profile is unavailable' USING ERRCODE = 'P0002';
  END IF;

  IF NOT public.is_current_member_active() THEN
    RAISE EXCEPTION 'Active member account required' USING ERRCODE = '42501';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(
    pg_catalog.least(v_user_id::text, p_target_id::text) || ':' ||
    pg_catalog.greatest(v_user_id::text, p_target_id::text), 0
  ));

  DELETE FROM public.swipes
  WHERE user_id = v_user_id AND target_id = p_target_id::text;

  INSERT INTO public.swipes (user_id, target_id, action)
  VALUES (v_user_id, p_target_id::text, p_action);

  IF p_action IN ('like', 'super_like') AND EXISTS (
    SELECT 1 FROM public.swipes s
    WHERE s.user_id = p_target_id AND s.target_id = v_user_id::text
      AND s.action IN ('like', 'super_like')
  ) THEN
    v_matched := true;
    v_a := pg_catalog.least(v_user_id, p_target_id);
    v_b := pg_catalog.greatest(v_user_id, p_target_id);
    v_conversation_id := v_a::text || ':' || v_b::text;
    INSERT INTO public.conversations (id, participant_a, participant_b)
    VALUES (v_conversation_id, v_a, v_b)
    ON CONFLICT (participant_a, participant_b) DO NOTHING;
  END IF;

  RETURN pg_catalog.jsonb_build_object(
    'matched', v_matched,
    'conversation_id', CASE WHEN v_matched THEN v_conversation_id ELSE NULL END
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.record_swipe(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_swipe(uuid, text) TO authenticated, service_role;

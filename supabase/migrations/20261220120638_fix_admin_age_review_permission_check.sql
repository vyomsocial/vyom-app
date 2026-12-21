CREATE OR REPLACE FUNCTION public.admin_review_age_restriction_v1(
  p_user_id uuid,
  p_action text,
  p_reason text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  -- The prior definition called a non-existent one-argument overload.
  -- Resolve the caller's identity from the verified JWT, never from caller input.
  IF auth.uid() IS NULL
     OR NOT public.admin_has_permission(auth.uid(), 'members.manage') THEN
    RAISE EXCEPTION 'Unauthorized admin action'
      USING ERRCODE = '42501';
  END IF;

  IF p_user_id IS NULL
     OR p_action NOT IN ('confirm_restriction', 'suspend', 'clear_review')
     OR length(coalesce(p_reason, '')) > 500 THEN
    RAISE EXCEPTION 'Invalid age review parameters'
      USING ERRCODE = '22023';
  END IF;

  PERFORM pg_catalog.set_config('vyom.age_review_bypass', 'true', true);

  IF p_action = 'suspend' THEN
    UPDATE public.user_profiles
    SET
      age_verification_status = 'suspended',
      account_eligibility = 'suspended',
      safety_review_status = 'reviewed',
      restriction_reason = NULLIF(pg_catalog.btrim(p_reason), '')
    WHERE user_id = p_user_id;

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = p_user_id;
  ELSIF p_action = 'confirm_restriction' THEN
    UPDATE public.user_profiles
    SET
      age_verification_status = 'age_restricted',
      account_eligibility = 'restricted_minor',
      safety_review_status = 'reviewed',
      restriction_reason = COALESCE(NULLIF(pg_catalog.btrim(p_reason), ''), 'Confirmed age restriction')
    WHERE user_id = p_user_id;

    UPDATE public.profiles
    SET is_suspended = true, is_incognito = true
    WHERE id = p_user_id;
  ELSE
    UPDATE public.user_profiles
    SET safety_review_status = 'reviewed'
    WHERE user_id = p_user_id;
  END IF;

  RETURN jsonb_build_object('ok', true, 'user_id', p_user_id, 'action', p_action);
END;
$function$;
REVOKE ALL ON FUNCTION public.admin_review_age_restriction_v1(uuid, text, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.admin_review_age_restriction_v1(uuid, text, text) FROM anon;
GRANT EXECUTE ON FUNCTION public.admin_review_age_restriction_v1(uuid, text, text) TO authenticated, service_role;

-- Add is_premium flag to public.profiles so admins can switch any normal profile to a Premium Gold profile.
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_premium boolean NOT NULL DEFAULT false;

REVOKE UPDATE (is_premium) ON public.profiles FROM anon, authenticated;

-- Update discoverable_profiles_v2 to also expose is_premium.
CREATE OR REPLACE VIEW public.discoverable_profiles_v2 AS
SELECT
  id,
  CASE
    WHEN (profile_field_sources ->> 'first_name') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN first_name
    ELSE NULL::text
  END AS first_name,
  CASE
    WHEN (profile_field_sources ->> 'age') = 'USER PROVIDED' THEN age
    ELSE NULL::integer
  END AS age,
  CASE
    WHEN (profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN gender
    ELSE NULL::text
  END AS gender,
  CASE
    WHEN (profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN bio
    ELSE NULL::text
  END AS bio,
  CASE
    WHEN (profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN profession
    ELSE NULL::text
  END AS profession,
  CASE
    WHEN (profile_field_sources ->> 'company') = 'USER PROVIDED' THEN company
    ELSE NULL::text
  END AS company,
  CASE
    WHEN (profile_field_sources ->> 'city') = 'USER PROVIDED' THEN city
    ELSE NULL::text
  END AS city,
  CASE
    WHEN (profile_field_sources ->> 'avatar_urls') = ANY (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN avatar_urls
    ELSE '{}'::text[]
  END AS avatar_urls,
  CASE
    WHEN (profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN archetype
    ELSE NULL::text
  END AS archetype,
  CASE
    WHEN (profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN attachment_style
    ELSE NULL::text
  END AS attachment_style,
  CASE
    WHEN (profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN love_languages
    ELSE '{}'::jsonb
  END AS love_languages,
  is_verified,
  created_at,
  '{}'::jsonb AS profile_field_sources,
  profile_type,
  is_official,
  is_premium
FROM public.profiles p
WHERE is_current_member_active()
  AND profile_type = 'real_user'
  AND age >= 18
  AND age <= 120
  AND (profile_field_sources ->> 'age') = 'USER PROVIDED'
  AND is_suspended IS FALSE
  AND is_incognito IS FALSE
  AND is_active_discoverable_auth_profile(id);

-- Update get_chat_partner_profiles_v1 to also return is_premium.
DROP FUNCTION IF EXISTS public.get_chat_partner_profiles_v1(uuid[]);
CREATE OR REPLACE FUNCTION public.get_chat_partner_profiles_v1(
  p_partner_ids uuid[]
)
RETURNS TABLE(
  id uuid,
  first_name text,
  full_name text,
  age int,
  avatar_url text,
  avatar_urls text[],
  last_active_at timestamptz,
  is_verified boolean,
  compatibility_score numeric,
  is_official boolean,
  is_premium boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    p.id,
    p.first_name,
    p.full_name,
    p.age,
    p.avatar_url,
    p.avatar_urls,
    p.last_active_at,
    p.is_verified,
    p.compatibility_score,
    p.is_official,
    p.is_premium
  FROM public.profiles p
  WHERE auth.uid() IS NOT NULL
    AND p.id = ANY(p_partner_ids)
    AND EXISTS (
      SELECT 1
      FROM public.conversations c
      WHERE (c.participant_a = auth.uid() AND c.participant_b = p.id)
         OR (c.participant_b = auth.uid() AND c.participant_a = p.id)
    );
$$;

REVOKE ALL ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_chat_partner_profiles_v1(uuid[]) TO authenticated;

-- Admin RPC to switch a member between normal and premium profile.
CREATE OR REPLACE FUNCTION public.admin_set_member_premium(
  p_user_id uuid,
  p_premium boolean,
  p_admin_user_id uuid,
  p_request_id uuid,
  p_reason text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare
  v_previous boolean;
  v_action text;
  v_result text;
begin
  if coalesce(auth.role(), '') <> 'service_role'
    or not public.admin_has_permission(p_admin_user_id, 'members.manage') then
    raise exception 'Authorized admin server credentials required' using errcode = '42501';
  end if;
  if length(btrim(coalesce(p_reason, ''))) < 8 or length(p_reason) > 500 then
    raise exception 'A valid administrative reason is required' using errcode = '22023';
  end if;
  select p.is_premium into v_previous
  from public.profiles p join auth.users u on u.id = p.id and u.deleted_at is null
  where p.id = p_user_id for update of p;
  v_action := case when p_premium then 'member_premium_enabled' else 'member_premium_disabled' end;
  if not found then
    insert into public.admin_audit_logs(request_id, admin_user_id, action, target_user_id,
      new_state, result, reason)
    values (p_request_id, p_admin_user_id, v_action, p_user_id,
      jsonb_build_object('is_premium', p_premium), 'failure', btrim(p_reason));
    return jsonb_build_object('ok', false, 'reason', 'not_found', 'request_id', p_request_id);
  end if;
  if v_previous is not distinct from p_premium then
    v_result := 'no_change';
  else
    update public.profiles
    set is_premium = p_premium,
        is_verified = case when p_premium then true else is_verified end,
        updated_at = now()
    where id = p_user_id;
    v_result := 'success';
  end if;
  insert into public.admin_audit_logs(request_id, admin_user_id, action, target_user_id,
    previous_state, new_state, result, reason)
  values (p_request_id, p_admin_user_id, v_action, p_user_id,
    jsonb_build_object('is_premium', v_previous), jsonb_build_object('is_premium', p_premium), v_result, btrim(p_reason));
  return jsonb_build_object('ok', true, 'changed', v_result = 'success', 'request_id', p_request_id);
end;
$function$;

REVOKE ALL ON FUNCTION public.admin_set_member_premium(uuid, boolean, uuid, uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.admin_set_member_premium(uuid, boolean, uuid, uuid, text) TO service_role;

NOTIFY pgrst, 'reload schema';

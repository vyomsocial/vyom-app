CREATE OR REPLACE FUNCTION private.vyom_users_same_social_bracket_v1(p_user_a uuid,p_user_b text)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
DECLARE v_target uuid;
BEGIN
 IF p_user_a IS NULL OR p_user_b IS NULL THEN RETURN false; END IF;
 IF p_user_b !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
   RETURN false;
 END IF;
 v_target:=p_user_b::uuid;
 IF private.vyom_users_same_social_bracket_v1(p_user_a,v_target) THEN RETURN true; END IF;
 RETURN private.vyom_user_is_adult_v1(p_user_a)
   AND EXISTS(SELECT 1 FROM public.profiles p
      WHERE p.id=v_target AND p.barg_user_id IS NOT NULL
      AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=p.id));
END;
$fn$;

CREATE OR REPLACE FUNCTION private.vyom_guard_friend_request_age_bracket_v1()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $fn$
BEGIN
 IF auth.uid() IS NULL THEN RETURN NEW; END IF;
 IF private.vyom_users_same_social_bracket_v1(NEW.requester_id,NEW.recipient_id) THEN RETURN NEW; END IF;
 IF private.vyom_user_is_adult_v1(NEW.requester_id)
 AND EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=NEW.recipient_id AND p.barg_user_id IS NOT NULL)
 AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=NEW.recipient_id) THEN
   RETURN NEW;
 END IF;
 RAISE EXCEPTION 'Connect requests are limited to users in the same age group.' USING ERRCODE='42501';
END;
$fn$;

DROP TRIGGER IF EXISTS friend_requests_age_bracket_guard_v1 ON public.friend_requests;
CREATE TRIGGER friend_requests_age_bracket_guard_v1
BEFORE INSERT OR UPDATE OF requester_id,recipient_id ON public.friend_requests
FOR EACH ROW EXECUTE FUNCTION private.vyom_guard_friend_request_age_bracket_v1();

REVOKE ALL ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,text) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION private.vyom_guard_friend_request_age_bracket_v1() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,text) TO authenticated,service_role;

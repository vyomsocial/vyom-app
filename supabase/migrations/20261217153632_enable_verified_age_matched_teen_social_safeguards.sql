CREATE OR REPLACE FUNCTION private.vyom_user_is_teen_social_eligible_v1(p_user_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
 SELECT COALESCE((SELECT private.vyom_user_age_v1(up.user_id) BETWEEN 12 AND 17
 AND up.age_tier='teen_12_17' AND up.teen_mode_enabled IS TRUE
 AND up.account_eligibility='teen_safeguarded'
 AND up.age_verification_status IN ('age_verified','active')
 AND up.parental_consent_status='verified' AND up.parental_consent_verified_at IS NOT NULL
 AND COALESCE(p.is_suspended,false)=false
 FROM public.user_profiles up JOIN public.profiles p ON p.id=up.user_id
 WHERE up.user_id=p_user_id),false);
$fn$;

CREATE OR REPLACE FUNCTION private.vyom_users_same_social_bracket_v1(p_user_a uuid,p_user_b uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
 SELECT (private.vyom_user_is_adult_v1(p_user_a) AND private.vyom_user_is_adult_v1(p_user_b))
 OR (private.vyom_user_is_teen_social_eligible_v1(p_user_a) AND private.vyom_user_is_teen_social_eligible_v1(p_user_b));
$fn$;

CREATE OR REPLACE FUNCTION private.vyom_users_same_social_bracket_v1(p_user_a uuid,p_user_b text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
 SELECT CASE WHEN p_user_b ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
 THEN private.vyom_users_same_social_bracket_v1(p_user_a,p_user_b::uuid) ELSE false END;
$fn$;

CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(p_other_user_id uuid)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
DECLARE v_user_id uuid:=auth.uid(); v_user_private boolean; v_other_private boolean; v_legacy_barg boolean:=false;
BEGIN
 IF v_user_id IS NULL OR p_other_user_id IS NULL OR p_other_user_id=v_user_id
 OR NOT public.is_current_member_active() OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN RETURN false; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=v_user_id AND COALESCE(p.is_suspended,false)=false)
 OR NOT EXISTS(SELECT 1 FROM public.profiles p WHERE p.id=p_other_user_id AND COALESCE(p.is_suspended,false)=false) THEN RETURN false; END IF;
 SELECT (p.barg_user_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM auth.users u WHERE u.id=p.id))
 INTO v_legacy_barg FROM public.profiles p WHERE p.id=p_other_user_id;
 IF v_legacy_barg THEN
   IF NOT private.vyom_user_is_adult_v1(v_user_id) THEN RETURN false; END IF;
 ELSIF NOT private.vyom_users_same_social_bracket_v1(v_user_id,p_other_user_id) THEN RETURN false;
 END IF;
 SELECT COALESCE(p.is_private,false) OR EXISTS(SELECT 1 FROM public.profile_visibility pv WHERE pv.user_id=p.id AND pv.profile_visibility='private')
 INTO v_user_private FROM public.profiles p WHERE p.id=v_user_id;
 SELECT COALESCE(p.is_private,false) OR EXISTS(SELECT 1 FROM public.profile_visibility pv WHERE pv.user_id=p.id AND pv.profile_visibility='private')
 INTO v_other_private FROM public.profiles p WHERE p.id=p_other_user_id;
 IF NOT v_user_private AND NOT v_other_private THEN RETURN true; END IF;
 RETURN EXISTS(SELECT 1 FROM public.friend_requests fr WHERE fr.status='accepted'
 AND ((fr.requester_id=v_user_id AND fr.recipient_id=p_other_user_id) OR (fr.requester_id=p_other_user_id AND fr.recipient_id=v_user_id)));
END;
$fn$;

CREATE OR REPLACE FUNCTION public.is_explore_post_visible(p_post_id uuid,p_viewer_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $fn$
 SELECT p_viewer_id IS NOT NULL AND p_viewer_id=(SELECT auth.uid())
 AND public.is_current_member_active()
 AND EXISTS(SELECT 1 FROM public.community_posts p
 WHERE p.id=p_post_id AND p.moderation_status='published'
 AND private.vyom_users_same_social_bracket_v1(p.user_id,p_viewer_id)
 AND ((p.visibility='public' AND p.community_id IS NULL)
 OR (p.visibility IN ('circle','community') AND p.community_id IS NOT NULL AND public.is_community_member(p.community_id)))
 AND NOT EXISTS(SELECT 1 FROM public.explore_user_controls c WHERE c.user_id=p_viewer_id AND c.target_user_id=p.user_id AND c.control IN ('block','mute'))
 AND NOT EXISTS(SELECT 1 FROM public.explore_hidden_posts h WHERE h.user_id=p_viewer_id AND h.post_id=p.id)
 AND NOT EXISTS(SELECT 1 FROM public.explore_user_controls c WHERE c.user_id=p.user_id AND c.target_user_id=p_viewer_id AND c.control='block'));
$fn$;

CREATE OR REPLACE FUNCTION public.create_community_comment(p_post_id uuid,p_content text,p_parent_comment_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $fn$
DECLARE v_user_id uuid:=auth.uid(); v_comment_id uuid; v_parent_post_id uuid; v_parent_parent_id uuid;
BEGIN
 IF v_user_id IS NULL OR NOT public.is_current_member_active() OR NOT public.is_explore_post_visible(p_post_id,v_user_id)
 THEN RAISE EXCEPTION 'Post is unavailable for comments.' USING ERRCODE='42501'; END IF;
 IF p_content IS NULL OR char_length(btrim(p_content)) NOT BETWEEN 1 AND 2000
 THEN RAISE EXCEPTION 'Comment must contain 1 to 2000 characters.' USING ERRCODE='22023'; END IF;
 IF p_parent_comment_id IS NOT NULL THEN
  SELECT c.post_id,c.parent_comment_id INTO v_parent_post_id,v_parent_parent_id FROM public.community_post_comments c WHERE c.id=p_parent_comment_id;
  IF NOT FOUND OR v_parent_post_id<>p_post_id OR v_parent_parent_id IS NOT NULL
  THEN RAISE EXCEPTION 'Replies must belong to this post and can be one level deep.' USING ERRCODE='22023'; END IF;
 END IF;
 INSERT INTO public.community_post_comments(post_id,user_id,parent_comment_id,content)
 VALUES(p_post_id,v_user_id,p_parent_comment_id,btrim(p_content)) RETURNING id INTO v_comment_id;
 RETURN jsonb_build_object('comment_id',v_comment_id,'status','published');
END;
$fn$;

DROP POLICY IF EXISTS community_members_adult_access_guard_v1 ON public.community_members;
CREATE POLICY community_members_social_age_guard_v1 ON public.community_members AS RESTRICTIVE FOR ALL TO authenticated
USING(private.vyom_users_same_social_bracket_v1(auth.uid(),user_id))
WITH CHECK(private.vyom_users_same_social_bracket_v1(auth.uid(),user_id));

DROP POLICY IF EXISTS community_messages_adult_access_guard_v1 ON public.community_messages;
CREATE POLICY community_messages_social_age_guard_v1 ON public.community_messages AS RESTRICTIVE FOR ALL TO authenticated
USING(private.vyom_users_same_social_bracket_v1(auth.uid(),user_id))
WITH CHECK(private.vyom_users_same_social_bracket_v1(auth.uid(),user_id));

DROP POLICY IF EXISTS community_posts_adult_access_guard_v1 ON public.community_posts;
CREATE POLICY community_posts_social_age_guard_v1 ON public.community_posts AS RESTRICTIVE FOR ALL TO authenticated
USING(private.vyom_users_same_social_bracket_v1(auth.uid(),user_id))
WITH CHECK(user_id=auth.uid() AND private.vyom_users_same_social_bracket_v1(auth.uid(),user_id));

DROP POLICY IF EXISTS friend_requests_adult_access_guard_v1 ON public.friend_requests;
CREATE POLICY friend_requests_social_age_guard_v1 ON public.friend_requests AS RESTRICTIVE FOR ALL TO authenticated
USING(private.vyom_users_same_social_bracket_v1(auth.uid(),requester_id) AND private.vyom_users_same_social_bracket_v1(auth.uid(),recipient_id))
WITH CHECK(requester_id=auth.uid() AND private.vyom_users_same_social_bracket_v1(auth.uid(),recipient_id));

DROP POLICY IF EXISTS user_follows_adult_access_guard_v1 ON public.user_follows;
CREATE POLICY user_follows_social_age_guard_v1 ON public.user_follows AS RESTRICTIVE FOR ALL TO authenticated
USING(private.vyom_users_same_social_bracket_v1(auth.uid(),follower_id) AND private.vyom_users_same_social_bracket_v1(auth.uid(),target_id))
WITH CHECK(follower_id=auth.uid() AND private.vyom_users_same_social_bracket_v1(auth.uid(),target_id));

DROP POLICY IF EXISTS profiles_adult_actor_guard_v1 ON public.profiles;
CREATE POLICY profiles_social_age_guard_v1 ON public.profiles AS RESTRICTIVE FOR ALL TO authenticated
USING(id=auth.uid() OR (private.vyom_user_is_eligible_member_v1(auth.uid()) AND private.vyom_users_same_social_bracket_v1(auth.uid(),id)))
WITH CHECK(id=auth.uid());

REVOKE ALL ON FUNCTION private.vyom_user_is_teen_social_eligible_v1(uuid) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,uuid) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_teen_social_eligible_v1(uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION private.vyom_users_same_social_bracket_v1(uuid,text) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.vyom_can_message_user_v1(uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.is_explore_post_visible(uuid,uuid) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.create_community_comment(uuid,text,uuid) TO authenticated,service_role;

CREATE OR REPLACE FUNCTION public.create_explore_post(
 p_post_type text,p_title text,p_content text,p_story_context text DEFAULT '',
 p_question text DEFAULT NULL,p_tags text[] DEFAULT '{}',p_connection_intention text DEFAULT NULL,
 p_visibility text DEFAULT 'public',p_community_id uuid DEFAULT NULL,
 p_media_object_key text DEFAULT NULL,p_media_type text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $fn$
DECLARE
 v_user_id uuid:=auth.uid();
 v_post_id uuid;
 v_media_owner uuid;
 v_media_folder text;
 v_count bigint;
 v_is_adult boolean;
 v_is_teen boolean;
BEGIN
 IF v_user_id IS NULL OR NOT public.is_current_member_active() THEN
  RAISE EXCEPTION 'Sign in with an active account to publish.' USING ERRCODE='42501';
 END IF;
 v_is_adult:=private.vyom_user_is_adult_v1(v_user_id);
 v_is_teen:=private.vyom_user_is_teen_social_eligible_v1(v_user_id);
 IF NOT (v_is_adult OR v_is_teen) OR NOT EXISTS(
   SELECT 1 FROM public.profiles p JOIN auth.users u ON u.id=p.id AND u.deleted_at IS NULL
   WHERE p.id=v_user_id AND p.profile_type='real_user'
     AND p.is_suspended IS FALSE AND p.is_incognito IS FALSE
 ) THEN
  RAISE EXCEPTION 'Complete an eligible public profile before publishing in Explore.' USING ERRCODE='42501';
 END IF;
 IF p_post_type IS NULL OR p_post_type NOT IN ('thought','vibe_check','question','experience','hidden_talent','activity_invitation','perspective','conversation') THEN
  RAISE EXCEPTION 'Choose a supported post type.' USING ERRCODE='22023';
 END IF;
 IF p_title IS NULL OR char_length(btrim(p_title)) NOT BETWEEN 1 AND 120
 OR p_content IS NULL OR char_length(btrim(p_content)) NOT BETWEEN 1 AND 5000
 OR coalesce(char_length(p_story_context),0)>3000 OR coalesce(char_length(p_question),0)>500 THEN
  RAISE EXCEPTION 'Check the title, post text, story, and question lengths.' USING ERRCODE='22023';
 END IF;
 IF p_connection_intention IS NOT NULL AND p_connection_intention NOT IN ('friendship','dating','activity_partner','conversation','just_sharing') THEN
  RAISE EXCEPTION 'Choose a supported connection intention.' USING ERRCODE='22023';
 END IF;
 IF v_is_teen AND p_connection_intention='dating' THEN
  RAISE EXCEPTION 'Dating features are available only to adults.' USING ERRCODE='42501';
 END IF;
 IF p_visibility IS NULL OR p_visibility NOT IN ('public','community')
 OR (p_visibility='public' AND p_community_id IS NOT NULL)
 OR (p_visibility='community' AND (p_community_id IS NULL OR NOT public.is_community_member(p_community_id))) THEN
  RAISE EXCEPTION 'This visibility setting is not available for the selected community.' USING ERRCODE='42501';
 END IF;
 IF coalesce(cardinality(p_tags),0)>10 THEN RAISE EXCEPTION 'Add no more than 10 interests or hashtags.' USING ERRCODE='22023'; END IF;
 IF EXISTS(SELECT 1 FROM unnest(coalesce(p_tags,'{}'::text[])) t(value) WHERE char_length(btrim(t.value)) NOT BETWEEN 1 AND 40) THEN
  RAISE EXCEPTION 'Each interest or hashtag must contain 1 to 40 characters.' USING ERRCODE='22023';
 END IF;
 IF (p_media_object_key IS NULL)<>(p_media_type IS NULL) OR (p_media_type IS NOT NULL AND p_media_type NOT IN ('image','video')) THEN
  RAISE EXCEPTION 'Choose a valid photo or video attachment.' USING ERRCODE='22023';
 END IF;
 IF p_media_object_key IS NOT NULL THEN
  v_media_folder:=CASE WHEN p_media_type='video' THEN 'vibe-videos' ELSE 'images' END;
  SELECT m.user_id INTO v_media_owner FROM public.user_media m
  WHERE m.object_key=p_media_object_key AND m.media_kind=CASE p_media_type WHEN 'video' THEN 'vibe_video' ELSE 'image' END;
  IF v_media_owner IS DISTINCT FROM v_user_id OR p_media_object_key NOT LIKE ('users/'||v_user_id::text||'/'||v_media_folder||'/%') THEN
   RAISE EXCEPTION 'The selected photo is unavailable.' USING ERRCODE='42501';
  END IF;
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(v_user_id::text,42));
 SELECT count(*) INTO v_count FROM public.community_posts p WHERE p.user_id=v_user_id AND p.created_at>now()-interval '1 hour';
 IF v_count>=10 THEN RAISE EXCEPTION 'You have reached the hourly post limit. Try again later.' USING ERRCODE='54000'; END IF;
 INSERT INTO public.community_posts(user_id,community_id,circle_name,title,content,tags,post_type,story_context,question,connection_intention,visibility,media_object_key,media_type,moderation_status)
 VALUES(v_user_id,p_community_id,'Explore',btrim(p_title),btrim(p_content),coalesce(p_tags,'{}'),p_post_type,btrim(coalesce(p_story_context,'')),nullif(btrim(coalesce(p_question,'')),''),p_connection_intention,p_visibility,p_media_object_key,p_media_type,'published')
 RETURNING id INTO v_post_id;
 RETURN jsonb_build_object('post_id',v_post_id,'status','published');
END;
$fn$;

CREATE OR REPLACE FUNCTION public.join_community(p_community_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $fn$
DECLARE v_user_id uuid:=auth.uid(); v_status text;
BEGIN
 IF v_user_id IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='28000'; END IF;
 IF NOT public.is_current_member_active()
 OR NOT (private.vyom_user_is_adult_v1(v_user_id) OR private.vyom_user_is_teen_social_eligible_v1(v_user_id)) THEN
  RAISE EXCEPTION 'An eligible account is required to join communities.' USING ERRCODE='42501';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.communities c WHERE c.id=p_community_id) THEN
  RAISE EXCEPTION 'Community not found.' USING ERRCODE='P0002';
 END IF;
 IF EXISTS(SELECT 1 FROM public.community_members cm
   WHERE cm.community_id=p_community_id AND cm.status='active'
   AND NOT private.vyom_users_same_social_bracket_v1(v_user_id,cm.user_id)) THEN
  RAISE EXCEPTION 'This community is not available for your age group.' USING ERRCODE='42501';
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(p_community_id::text||':'||v_user_id::text,0));
 SELECT m.status INTO v_status FROM public.community_members m
 WHERE m.community_id=p_community_id AND m.user_id=v_user_id FOR UPDATE;
 IF v_status='active' THEN RETURN jsonb_build_object('status','active'); END IF;
 IF v_status IS NULL THEN
  INSERT INTO public.community_members(community_id,user_id,role,status) VALUES(p_community_id,v_user_id,'member','active');
 ELSE
  UPDATE public.community_members SET status='active',role='member',updated_at=now()
  WHERE community_id=p_community_id AND user_id=v_user_id;
 END IF;
 RETURN jsonb_build_object('status','active');
END;
$fn$;

GRANT EXECUTE ON FUNCTION public.create_explore_post(text,text,text,text,text,text[],text,text,uuid,text,text) TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.join_community(uuid) TO authenticated,service_role;

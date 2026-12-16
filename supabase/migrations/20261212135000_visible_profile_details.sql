CREATE OR REPLACE FUNCTION public.fetch_visible_profile_details_v1(
  p_user_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_viewer_id uuid := auth.uid();
  v_is_owner boolean;
  v_is_connected boolean;
  v_is_private boolean;
  v_is_suspended boolean;
  v_profile_visibility text := 'connections';
  v_photo_visibility text := 'connections';
  v_age_visible boolean := true;
  v_gender_visible text := 'visible';
  v_pronouns_visible text := 'connections';
  v_interests_visible text := 'visible';
  v_lifestyle_visible text := 'connections';
  v_online_status boolean := true;
  v_approximate_distance boolean := true;
  v_discoverability text := 'everyone';
  v_message_permissions text := 'connections';
  v_can_view_extended boolean;
  v_can_view_photos boolean;
  v_can_view_gender boolean;
  v_can_view_pronouns boolean;
  v_can_view_interests boolean;
  v_can_view_lifestyle boolean;
  v_user_profile jsonb;
  v_personality_profile jsonb;
  v_interest_profile jsonb;
  v_lifestyle_profile jsonb;
  v_relationship_preferences jsonb;
  v_social_preferences jsonb;
  v_physical_profile jsonb;
  v_prompts jsonb;
BEGIN
  IF v_viewer_id IS NULL OR p_user_id IS NULL THEN
    RAISE EXCEPTION 'Authentication and profile ID are required'
      USING ERRCODE = '42501';
  END IF;
  IF NOT public.is_current_member_active()
     OR NOT private.vyom_current_user_is_adult_v1() THEN
    RAISE EXCEPTION 'An active adult account is required'
      USING ERRCODE = '42501';
  END IF;

  SELECT
    COALESCE(p.is_private, false)
      OR COALESCE(pv.profile_visibility = 'private', false),
    COALESCE(p.is_suspended, false),
    COALESCE(pv.profile_visibility, 'connections'),
    COALESCE(
      pv.photo_visibility,
      CASE
        WHEN COALESCE(p.is_private, false)
          OR COALESCE(pv.profile_visibility = 'private', false)
        THEN 'connections'
        ELSE 'everyone'
      END
    ),
    COALESCE(pv.age_visible, true),
    COALESCE(pv.gender_visible, 'visible'),
    COALESCE(pv.pronouns_visible, 'connections'),
    COALESCE(pv.interests_visible, 'visible'),
    COALESCE(pv.lifestyle_visible, 'connections'),
    COALESCE(pv.online_status, true),
    COALESCE(pv.approximate_distance, true),
    COALESCE(pv.discoverability, 'everyone'),
    COALESCE(pv.message_permissions, 'connections')
  INTO
    v_is_private,
    v_is_suspended,
    v_profile_visibility,
    v_photo_visibility,
    v_age_visible,
    v_gender_visible,
    v_pronouns_visible,
    v_interests_visible,
    v_lifestyle_visible,
    v_online_status,
    v_approximate_distance,
    v_discoverability,
    v_message_permissions
  FROM public.profiles p
  LEFT JOIN public.profile_visibility pv ON pv.user_id = p.id
  WHERE p.id = p_user_id;

  IF NOT FOUND OR v_is_suspended THEN
    RETURN NULL;
  END IF;

  v_is_owner := v_viewer_id = p_user_id;
  v_is_connected := v_is_owner OR EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_viewer_id AND fr.recipient_id = p_user_id)
        OR (fr.requester_id = p_user_id AND fr.recipient_id = v_viewer_id)
      )
  );

  IF NOT v_is_owner AND EXISTS (
    SELECT 1
    FROM public.explore_user_controls c
    WHERE c.control = 'block'
      AND (
        (c.user_id = v_viewer_id AND c.target_user_id = p_user_id)
        OR (c.user_id = p_user_id AND c.target_user_id = v_viewer_id)
      )
  ) THEN
    RETURN NULL;
  END IF;

  IF v_is_private AND NOT v_is_connected THEN
    RETURN NULL;
  END IF;

  v_can_view_extended :=
    v_is_connected
    OR v_profile_visibility = 'public';
  v_can_view_photos :=
    v_is_owner
    OR v_photo_visibility IN ('public', 'everyone')
    OR (v_photo_visibility = 'connections' AND v_is_connected);
  v_can_view_gender :=
    v_is_owner
    OR v_gender_visible IN ('visible', 'everyone')
    OR (v_gender_visible = 'connections' AND v_is_connected);
  v_can_view_pronouns :=
    v_is_owner
    OR v_pronouns_visible IN ('visible', 'everyone')
    OR (v_pronouns_visible = 'connections' AND v_is_connected);
  v_can_view_interests :=
    v_is_owner
    OR v_interests_visible IN ('visible', 'everyone')
    OR (v_interests_visible = 'connections' AND v_is_connected);
  v_can_view_lifestyle :=
    v_is_owner
    OR v_lifestyle_visible IN ('visible', 'everyone')
    OR (v_lifestyle_visible = 'connections' AND v_is_connected);

  SELECT jsonb_build_object(
    'user_id', up.user_id,
    'display_name', up.display_name,
    'gender', CASE WHEN v_can_view_gender THEN up.gender END,
    'pronouns', CASE WHEN v_can_view_pronouns THEN up.pronouns END,
    'headline', up.headline,
    'bio', up.bio,
    'short_bio', up.short_bio,
    'personal_intro', up.personal_intro,
    'about_me', up.about_me,
    'things_i_enjoy', up.things_i_enjoy,
    'personal_strengths', up.personal_strengths,
    'what_makes_happy', up.what_makes_happy,
    'ideal_weekend', up.ideal_weekend,
    'what_people_know', up.what_people_know,
    'city', up.city,
    'state', up.state,
    'country', up.country,
    'hometown', up.hometown,
    'languages', up.languages,
    'education', up.education,
    'profession', up.profession,
    'industry', up.industry,
    'job_title', up.job_title,
    'work_mode', up.work_mode
  )
  INTO v_user_profile
  FROM public.user_profiles up
  WHERE up.user_id = p_user_id;

  IF v_can_view_extended THEN
    SELECT to_jsonb(pp) - 'updated_at'
    INTO v_personality_profile
    FROM public.personality_profiles pp
    WHERE pp.user_id = p_user_id;

    SELECT to_jsonb(sp) - 'updated_at'
    INTO v_social_preferences
    FROM public.social_preferences sp
    WHERE sp.user_id = p_user_id;

    SELECT jsonb_build_object(
      'user_id', rp.user_id,
      'relationship_intention', rp.relationship_intention,
      'relationship_pace', rp.relationship_pace,
      'communication_preference', rp.communication_preference,
      'ideal_first_date', rp.ideal_first_date,
      'relationship_values', rp.relationship_values,
      'partner_qualities', rp.partner_qualities,
      'future_goals', rp.future_goals
    )
    INTO v_relationship_preferences
    FROM public.relationship_preferences rp
    WHERE rp.user_id = p_user_id;

    SELECT to_jsonb(pp) - 'updated_at'
    INTO v_physical_profile
    FROM public.physical_profiles pp
    WHERE pp.user_id = p_user_id;
  END IF;

  IF v_can_view_interests THEN
    SELECT to_jsonb(ip) - 'updated_at'
    INTO v_interest_profile
    FROM public.interest_profiles ip
    WHERE ip.user_id = p_user_id;
    IF v_interest_profile IS NULL THEN
      v_interest_profile := jsonb_build_object(
        'user_id', p_user_id,
        'interests', '[]'::jsonb,
        'hobbies', '[]'::jsonb,
        'favourite_interests', '[]'::jsonb,
        'custom_interests', '[]'::jsonb
      );
    END IF;
  END IF;

  IF v_can_view_lifestyle THEN
    SELECT to_jsonb(lp) - 'updated_at'
    INTO v_lifestyle_profile
    FROM public.lifestyle_profiles lp
    WHERE lp.user_id = p_user_id;
  END IF;

  IF v_can_view_extended THEN
    SELECT COALESCE(
      jsonb_agg(to_jsonb(pr) - 'created_at' ORDER BY pr.created_at),
      '[]'::jsonb
    )
    INTO v_prompts
    FROM public.profile_prompts pr
    WHERE pr.user_id = p_user_id;
  ELSE
    v_prompts := '[]'::jsonb;
  END IF;

  RETURN jsonb_build_object(
    'user_profile', v_user_profile,
    'personality_profile', v_personality_profile,
    'interest_profile', v_interest_profile,
    'lifestyle_profile', v_lifestyle_profile,
    'relationship_preferences', v_relationship_preferences,
    'social_preferences', v_social_preferences,
    'physical_profile', v_physical_profile,
    'prompts', v_prompts,
    'visibility', jsonb_build_object(
      'user_id', p_user_id,
      'profile_visibility', v_profile_visibility,
      'photo_visibility', v_photo_visibility,
      'can_view_photos', v_can_view_photos,
      'age_visible', v_age_visible,
      'gender_visible', v_gender_visible,
      'pronouns_visible', v_pronouns_visible,
      'interests_visible', v_interests_visible,
      'lifestyle_visible', v_lifestyle_visible,
      'online_status', v_online_status,
      'approximate_distance', v_approximate_distance,
      'discoverability', v_discoverability,
      'message_permissions', v_message_permissions
    )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.fetch_visible_profile_details_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fetch_visible_profile_details_v1(uuid)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

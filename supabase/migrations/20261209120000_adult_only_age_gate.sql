-- Adult-only access foundation. This migration deliberately refuses to alter
-- historical profiles; reconcile every preflight failure before applying it.

DO $$
DECLARE
  v_missing_dob integer;
  v_invalid_dob integer;
  v_age_mismatch integer;
BEGIN
  IF pg_catalog.to_regclass('public.profiles') IS NULL
     OR pg_catalog.to_regclass('public.user_profiles') IS NULL THEN
    RAISE EXCEPTION
      'Adult-only age gate requires public.profiles and public.user_profiles';
  END IF;

  SELECT pg_catalog.count(*)::integer
  INTO v_missing_dob
  FROM public.profiles AS p
  LEFT JOIN public.user_profiles AS up ON up.user_id = p.id
  WHERE COALESCE(p.profile_type, 'real_user') = 'real_user'
    AND up.date_of_birth_private IS NULL;

  SELECT pg_catalog.count(*)::integer
  INTO v_invalid_dob
  FROM public.profiles AS p
  JOIN public.user_profiles AS up ON up.user_id = p.id
  WHERE COALESCE(p.profile_type, 'real_user') = 'real_user'
    AND (
      EXTRACT(
        year FROM pg_catalog.age(
          CURRENT_DATE,
          (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
        )
      ) < 18
      OR EXTRACT(
        year FROM pg_catalog.age(
          CURRENT_DATE,
          (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
        )
      ) > 120
    );

  SELECT pg_catalog.count(*)::integer
  INTO v_age_mismatch
  FROM public.profiles AS p
  JOIN public.user_profiles AS up ON up.user_id = p.id
  WHERE COALESCE(p.profile_type, 'real_user') = 'real_user'
    AND p.age IS DISTINCT FROM EXTRACT(
      year FROM pg_catalog.age(
        CURRENT_DATE,
        (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
      )
    )::integer;

  IF v_invalid_dob > 0 OR v_age_mismatch > 0 THEN
    RAISE EXCEPTION
      'Adult-only preflight failed; missing DOB rows: %, invalid ages: %, profile-age mismatches: %. No rows were changed.',
      v_missing_dob, v_invalid_dob, v_age_mismatch;
  END IF;
  IF v_missing_dob > 0 THEN
    RAISE NOTICE 'Adult-only preflight: % legacy real_user profiles have NULL date_of_birth_private and will remain gated until DOB verification.', v_missing_dob;
  END IF;
END;
$$;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon;
GRANT USAGE ON SCHEMA private TO authenticated;

CREATE OR REPLACE FUNCTION private.vyom_user_age_v1(p_user_id uuid)
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT CASE
    WHEN up.date_of_birth_private IS NULL THEN NULL
    ELSE EXTRACT(
      year FROM pg_catalog.age(
        CURRENT_DATE,
        (up.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
      )
    )::integer
  END
  FROM public.user_profiles AS up
  WHERE up.user_id = p_user_id;
$$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_age_v1(p_user_id) BETWEEN 18 AND 120,
    false
  );
$$;

CREATE OR REPLACE FUNCTION private.vyom_user_is_adult_v1(p_user_id text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT CASE
    WHEN p_user_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      THEN private.vyom_user_is_adult_v1(p_user_id::uuid)
    ELSE false
  END;
$$;

CREATE OR REPLACE FUNCTION private.vyom_current_user_is_adult_v1()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    private.vyom_user_is_adult_v1((SELECT auth.uid())),
    false
  );
$$;

REVOKE ALL ON FUNCTION private.vyom_user_age_v1(uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.vyom_user_is_adult_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_user_is_adult_v1(uuid)
  TO authenticated;
REVOKE ALL ON FUNCTION private.vyom_current_user_is_adult_v1()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.vyom_current_user_is_adult_v1()
  TO authenticated;

CREATE OR REPLACE FUNCTION private.vyom_guard_private_dob_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_age integer;
BEGIN
  IF TG_OP = 'UPDATE'
     AND OLD.date_of_birth_private IS NOT NULL
     AND NEW.date_of_birth_private IS DISTINCT FROM OLD.date_of_birth_private THEN
    RAISE EXCEPTION 'Date of birth is locked; use the age-review process'
      USING ERRCODE = '42501';
  END IF;

  IF NEW.date_of_birth_private IS NULL THEN
    IF NEW.display_name IS NOT NULL OR NEW.gender IS NOT NULL
       OR NEW.pronouns IS NOT NULL OR NEW.headline IS NOT NULL
       OR NEW.bio IS NOT NULL OR NEW.short_bio IS NOT NULL
       OR NEW.personal_intro IS NOT NULL OR NEW.about_me IS NOT NULL
       OR NEW.things_i_enjoy IS NOT NULL OR NEW.personal_strengths IS NOT NULL
       OR NEW.what_makes_happy IS NOT NULL OR NEW.ideal_weekend IS NOT NULL
       OR NEW.what_people_know IS NOT NULL OR NEW.city IS NOT NULL
       OR NEW.state IS NOT NULL OR NEW.country IS NOT NULL
       OR NEW.hometown IS NOT NULL OR NEW.education IS NOT NULL
       OR NEW.profession IS NOT NULL OR NEW.industry IS NOT NULL
       OR NEW.job_title IS NOT NULL OR NEW.work_mode IS NOT NULL
       OR NEW.instagram_id IS NOT NULL
       OR pg_catalog.cardinality(COALESCE(NEW.languages, ARRAY[]::text[])) > 0 THEN
      RAISE EXCEPTION 'Complete the adult age check before saving profile details'
        USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
  END IF;

  v_age := EXTRACT(
    year FROM pg_catalog.age(
      CURRENT_DATE,
      (NEW.date_of_birth_private::timestamptz AT TIME ZONE 'UTC')::date
    )
  )::integer;

  IF v_age < 18 OR v_age > 120 THEN
    RAISE EXCEPTION 'VYOM is restricted to adults aged 18 through 120'
      USING ERRCODE = '22023';
  END IF;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION private.vyom_guard_public_profile_age_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_age integer;
BEGIN
  IF COALESCE(NEW.profile_type, 'real_user') <> 'real_user' THEN
    RETURN NEW;
  END IF;

  v_age := private.vyom_user_age_v1(NEW.id);
  IF v_age IS NULL OR v_age < 18 OR v_age > 120 THEN
    RAISE EXCEPTION 'An eligible adult date of birth is required'
      USING ERRCODE = '42501';
  END IF;

  NEW.age := v_age;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_private_dob_v1()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.vyom_guard_public_profile_age_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_private_dob_adult_guard_v1
  ON public.user_profiles;
CREATE TRIGGER vyom_private_dob_adult_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.user_profiles
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_private_dob_v1();

DROP TRIGGER IF EXISTS vyom_public_profile_age_guard_v1
  ON public.profiles;
CREATE TRIGGER vyom_public_profile_age_guard_v1
  BEFORE INSERT OR UPDATE OF age, profile_type
  ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_public_profile_age_v1();

DROP POLICY IF EXISTS profiles_adult_actor_guard_v1 ON public.profiles;
CREATE POLICY profiles_adult_actor_guard_v1
  ON public.profiles
  AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (private.vyom_current_user_is_adult_v1())
  WITH CHECK (private.vyom_current_user_is_adult_v1());

CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(
  p_other_user_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_user_private boolean;
  v_other_private boolean;
BEGIN
  IF v_user_id IS NULL OR p_other_user_id IS NULL
     OR p_other_user_id = v_user_id
     OR NOT private.vyom_user_is_adult_v1(v_user_id)
     OR NOT private.vyom_user_is_adult_v1(p_other_user_id)
     OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
    RETURN false;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_user_id
  ) OR NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = p_other_user_id
  ) THEN
    RETURN false;
  END IF;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1 FROM public.profile_visibility pv
        WHERE pv.user_id = p.id AND pv.profile_visibility = 'private'
      )
  INTO v_user_private
  FROM public.profiles p WHERE p.id = v_user_id;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1 FROM public.profile_visibility pv
        WHERE pv.user_id = p.id AND pv.profile_visibility = 'private'
      )
  INTO v_other_private
  FROM public.profiles p WHERE p.id = p_other_user_id;

  IF NOT v_user_private AND NOT v_other_private THEN
    RETURN true;
  END IF;

  RETURN EXISTS (
    SELECT 1 FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_user_id AND fr.recipient_id = p_other_user_id)
        OR (fr.requester_id = p_other_user_id AND fr.recipient_id = v_user_id)
      )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_can_message_user_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_message_user_v1(uuid)
  TO authenticated;

-- Restrictive row guards protect direct PostgREST access in addition to RPCs.
DROP POLICY IF EXISTS community_posts_adult_access_guard_v1
  ON public.community_posts;
CREATE POLICY community_posts_adult_access_guard_v1
  ON public.community_posts AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  );

DROP POLICY IF EXISTS vyom_reels_adult_access_guard_v1 ON public.vyom_reels;
CREATE POLICY vyom_reels_adult_access_guard_v1
  ON public.vyom_reels AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  );

DROP POLICY IF EXISTS friend_requests_adult_access_guard_v1
  ON public.friend_requests;
CREATE POLICY friend_requests_adult_access_guard_v1
  ON public.friend_requests AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(requester_id)
    AND private.vyom_user_is_adult_v1(recipient_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(requester_id)
    AND private.vyom_user_is_adult_v1(recipient_id)
  );

DROP POLICY IF EXISTS user_follows_adult_access_guard_v1
  ON public.user_follows;
CREATE POLICY user_follows_adult_access_guard_v1
  ON public.user_follows AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(follower_id)
    AND private.vyom_user_is_adult_v1(target_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(follower_id)
    AND private.vyom_user_is_adult_v1(target_id)
  );

DROP POLICY IF EXISTS community_members_adult_access_guard_v1
  ON public.community_members;
CREATE POLICY community_members_adult_access_guard_v1
  ON public.community_members AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  );

DROP POLICY IF EXISTS community_join_requests_adult_access_guard_v1
  ON public.community_join_requests;
CREATE POLICY community_join_requests_adult_access_guard_v1
  ON public.community_join_requests AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  );

DROP POLICY IF EXISTS stories_adult_access_guard_v1 ON public.stories;
CREATE POLICY stories_adult_access_guard_v1
  ON public.stories AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(user_id)
  );

DROP POLICY IF EXISTS community_messages_adult_access_guard_v1
  ON public.community_messages;
CREATE POLICY community_messages_adult_access_guard_v1
  ON public.community_messages AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(sender_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(sender_id)
  );

DO $$
DECLARE
  v_table text;
BEGIN
  FOREACH v_table IN ARRAY ARRAY[
    'personality_profiles',
    'interest_profiles',
    'lifestyle_profiles',
    'relationship_preferences',
    'social_preferences',
    'physical_profiles',
    'profile_media',
    'profile_prompts',
    'profile_visibility',
    'consent_records'
  ]
  LOOP
    EXECUTE pg_catalog.format(
      'DROP POLICY IF EXISTS adult_profile_owner_guard_v1 ON public.%I',
      v_table
    );
    EXECUTE pg_catalog.format(
      'CREATE POLICY adult_profile_owner_guard_v1 ON public.%I AS RESTRICTIVE FOR ALL TO authenticated USING (private.vyom_current_user_is_adult_v1()) WITH CHECK (private.vyom_current_user_is_adult_v1())',
      v_table
    );
  END LOOP;
END;
$$;

DROP POLICY IF EXISTS conversations_adult_access_guard_v1
  ON public.conversations;
CREATE POLICY conversations_adult_access_guard_v1
  ON public.conversations AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(participant_a)
    AND private.vyom_user_is_adult_v1(participant_b)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(participant_a)
    AND private.vyom_user_is_adult_v1(participant_b)
  );

DROP POLICY IF EXISTS messages_adult_access_guard_v1 ON public.messages;
CREATE POLICY messages_adult_access_guard_v1
  ON public.messages AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(sender_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(sender_id)
  );

DROP POLICY IF EXISTS calls_adult_access_guard_v1 ON public.calls;
CREATE POLICY calls_adult_access_guard_v1
  ON public.calls AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(caller_id)
    AND private.vyom_user_is_adult_v1(receiver_id)
  )
  WITH CHECK (
    private.vyom_current_user_is_adult_v1()
    AND private.vyom_user_is_adult_v1(caller_id)
    AND private.vyom_user_is_adult_v1(receiver_id)
  );

DROP POLICY IF EXISTS adult_profile_media_upload_guard_v1
  ON storage.objects;
CREATE POLICY adult_profile_media_upload_guard_v1
  ON storage.objects AS RESTRICTIVE FOR ALL TO authenticated
  USING (
    bucket_id NOT IN ('profile-photos', 'private-profile-media', 'chat-media')
    OR private.vyom_current_user_is_adult_v1()
  )
  WITH CHECK (
    bucket_id NOT IN ('profile-photos', 'private-profile-media', 'chat-media')
    OR private.vyom_current_user_is_adult_v1()
  );

CREATE OR REPLACE VIEW public.discoverable_profiles_v2 AS
SELECT
  id,
  CASE WHEN (profile_field_sources ->> 'first_name') = ANY
    (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN first_name ELSE NULL::text END AS first_name,
  CASE WHEN (profile_field_sources ->> 'age') = 'USER PROVIDED' THEN age ELSE NULL::integer END AS age,
  CASE WHEN (profile_field_sources ->> 'gender') = 'USER PROVIDED' THEN gender ELSE NULL::text END AS gender,
  CASE WHEN (profile_field_sources ->> 'bio') = 'USER PROVIDED' THEN bio ELSE NULL::text END AS bio,
  CASE WHEN (profile_field_sources ->> 'profession') = 'USER PROVIDED' THEN profession ELSE NULL::text END AS profession,
  CASE WHEN (profile_field_sources ->> 'company') = 'USER PROVIDED' THEN company ELSE NULL::text END AS company,
  CASE WHEN (profile_field_sources ->> 'city') = 'USER PROVIDED' THEN city ELSE NULL::text END AS city,
  CASE WHEN (profile_field_sources ->> 'avatar_urls') = ANY
    (ARRAY['USER PROVIDED', 'OAUTH PROVIDED']) THEN avatar_urls ELSE '{}'::text[] END AS avatar_urls,
  CASE WHEN (profile_field_sources ->> 'archetype') = 'USER PROVIDED' THEN archetype ELSE NULL::text END AS archetype,
  CASE WHEN (profile_field_sources ->> 'attachment_style') = 'USER PROVIDED' THEN attachment_style ELSE NULL::text END AS attachment_style,
  CASE WHEN (profile_field_sources ->> 'love_languages') = 'USER PROVIDED' THEN love_languages ELSE '{}'::jsonb END AS love_languages,
  is_verified,
  created_at,
  '{}'::jsonb AS profile_field_sources,
  profile_type,
  is_official,
  is_premium
FROM public.profiles p
WHERE private.vyom_current_user_is_adult_v1()
  AND private.vyom_user_is_adult_v1(p.id)
  AND is_current_member_active()
  AND profile_type = 'real_user'
  AND age BETWEEN 18 AND 120
  AND (profile_field_sources ->> 'age') = 'USER PROVIDED'
  AND is_suspended IS FALSE
  AND is_incognito IS FALSE
  AND is_active_discoverable_auth_profile(id)
  AND NOT EXISTS (
    SELECT 1 FROM public.explore_user_controls c
    WHERE c.control = 'block'
      AND (
        (c.user_id = (SELECT auth.uid()) AND c.target_user_id = p.id)
        OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = p.id)
      )
  );

-- Keep the SECURITY DEFINER nearby RPCs age-aware; their owner bypasses RLS.
CREATE OR REPLACE FUNCTION public.nearby_profiles_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(profile jsonb, distance_km double precision)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
      AND private.vyom_current_user_is_adult_v1()
      AND public.is_current_member_active()
  ), candidates AS (
    SELECT to_jsonb(p) AS profile_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.profiles p
    JOIN public.vyom_user_locations l ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin o
    WHERE l.user_id <> (SELECT auth.uid())
      AND private.vyom_user_is_adult_v1(l.user_id)
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND coalesce(to_jsonb(p)->>'profile_type', 'real_user') = 'real_user'
      AND NOT EXISTS (
        SELECT 1 FROM public.profile_visibility pv
        WHERE pv.user_id = l.user_id
          AND (pv.discoverability::text IN ('false', 'hidden', 'off', 'private', 'none') OR pv.profile_visibility = 'private')
      )
      AND NOT EXISTS (
        SELECT 1 FROM public.explore_user_controls c
        WHERE c.control = 'block'
          AND ((c.user_id = (SELECT auth.uid()) AND c.target_user_id = l.user_id)
            OR (c.target_user_id = (SELECT auth.uid()) AND c.user_id = l.user_id))
      )
  )
  SELECT jsonb_strip_nulls(jsonb_build_object(
      'id', profile_row->'id', 'first_name', profile_row->'first_name',
      'full_name', profile_row->'full_name', 'barg_full_name', profile_row->'barg_full_name',
      'age', profile_row->'age', 'profession', profile_row->'profession',
      'archetype', profile_row->'archetype', 'city', profile_row->'city',
      'location', profile_row->'location', 'bio', profile_row->'bio',
      'avatar_url', profile_row->'avatar_url', 'avatar_urls', profile_row->'avatar_urls',
      'tags', profile_row->'tags', 'compatibility_score', profile_row->'compatibility_score',
      'is_verified', profile_row->'is_verified', 'is_official', profile_row->'is_official',
      'is_premium', profile_row->'is_premium', 'zodiac', profile_row->'zodiac'
    )), candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE FUNCTION public.nearby_community_posts_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(post jsonb, distance_km double precision)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
      AND private.vyom_current_user_is_adult_v1()
  ), candidates AS (
    SELECT to_jsonb(c) AS post_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.community_posts c
    JOIN public.vyom_user_locations l ON l.user_id::text = to_jsonb(c)->>'user_id'
    JOIN public.profiles p ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin o
    WHERE c.community_id IS NULL AND c.visibility = 'public'
      AND c.is_private IS NOT TRUE
      AND private.vyom_user_is_adult_v1(l.user_id)
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND NOT EXISTS (
        SELECT 1 FROM public.explore_user_controls ctrl
        WHERE ctrl.control = 'block'
          AND ((ctrl.user_id = (SELECT auth.uid()) AND ctrl.target_user_id = l.user_id)
            OR (ctrl.target_user_id = (SELECT auth.uid()) AND ctrl.user_id = l.user_id))
      )
  )
  SELECT jsonb_strip_nulls(jsonb_build_object(
      'id', post_row->'id', 'user_id', post_row->'user_id',
      'author_name', post_row->'author_name', 'author_avatar', post_row->'author_avatar',
      'circle_name', post_row->'circle_name', 'title', post_row->'title',
      'content', post_row->'content', 'media_url', post_row->'media_url',
      'tags', post_row->'tags', 'likes_count', post_row->'likes_count',
      'comments_count', post_row->'comments_count', 'created_at', post_row->'created_at'
    )), candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

CREATE OR REPLACE FUNCTION public.nearby_vyom_reels_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(reel jsonb, distance_km double precision)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
      AND private.vyom_current_user_is_adult_v1()
  ), candidates AS (
    SELECT to_jsonb(r) AS reel_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.vyom_reels r
    JOIN public.vyom_user_locations l ON l.user_id::text = to_jsonb(r)->>'user_id'
    JOIN public.profiles p ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin o
    WHERE coalesce((to_jsonb(r)->>'is_private')::boolean, false) = false
      AND coalesce(to_jsonb(r)->>'visibility', 'public') = 'public'
      AND private.vyom_user_is_adult_v1(l.user_id)
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND NOT EXISTS (
        SELECT 1 FROM public.explore_user_controls ctrl
        WHERE ctrl.control = 'block'
          AND ((ctrl.user_id = (SELECT auth.uid()) AND ctrl.target_user_id = l.user_id)
            OR (ctrl.target_user_id = (SELECT auth.uid()) AND ctrl.user_id = l.user_id))
      )
  )
  SELECT jsonb_strip_nulls(jsonb_build_object(
      'id', reel_row->'id', 'user_id', reel_row->'user_id',
      'video_url', reel_row->'video_url', 'thumbnail_url', reel_row->'thumbnail_url',
      'prompt', reel_row->'prompt', 'audio_track', reel_row->'audio_track',
      'caption', reel_row->'caption', 'created_at', reel_row->'created_at',
      'author_name', reel_row->'author_name'
    )), candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

REVOKE ALL ON FUNCTION public.nearby_profiles_v1(double precision, integer)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.nearby_community_posts_v1(double precision, integer)
  FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.nearby_vyom_reels_v1(double precision, integer)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.nearby_profiles_v1(double precision, integer)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.nearby_community_posts_v1(double precision, integer)
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.nearby_vyom_reels_v1(double precision, integer)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

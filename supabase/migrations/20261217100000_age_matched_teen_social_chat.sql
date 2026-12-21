BEGIN;

DO $$
BEGIN
  IF pg_catalog.to_regclass('public.user_profiles') IS NULL
     OR pg_catalog.to_regclass('public.profiles') IS NULL
     OR pg_catalog.to_regclass('public.messages') IS NULL
     OR pg_catalog.to_regclass('public.conversations') IS NULL
     OR pg_catalog.to_regclass('public.calls') IS NULL
     OR pg_catalog.to_regclass('public.friend_requests') IS NULL
     OR pg_catalog.to_regclass('public.user_follows') IS NULL
     OR pg_catalog.to_regclass('public.profile_visibility') IS NULL
     OR pg_catalog.to_regclass('public.communities') IS NULL
     OR pg_catalog.to_regclass('public.community_members') IS NULL
     OR pg_catalog.to_regclass('public.community_posts') IS NULL
     OR pg_catalog.to_regclass('public.community_join_requests') IS NULL
     OR pg_catalog.to_regclass('public.community_messages') IS NULL
     OR pg_catalog.to_regprocedure(
       'private.vyom_users_same_age_bracket_v1(uuid,uuid)'
     ) IS NULL
     OR pg_catalog.to_regprocedure(
       'private.vyom_user_is_eligible_member_v1(uuid)'
     ) IS NULL
     OR pg_catalog.to_regprocedure(
       'private.vyom_user_is_adult_v1(uuid)'
     ) IS NULL
     OR pg_catalog.to_regprocedure(
       'public.vyom_pair_is_blocked_v1(uuid)'
     ) IS NULL THEN
    RAISE EXCEPTION
      'Age-matched teen chat requires the existing VYOM age and social schema';
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION private.vyom_community_user_age_compatible_v1(
  p_community_id uuid,
  p_user_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_creator_id uuid;
BEGIN
  IF p_community_id IS NULL
     OR NOT private.vyom_user_is_eligible_member_v1(p_user_id) THEN
    RETURN false;
  END IF;

  SELECT c.created_by
  INTO v_creator_id
  FROM public.communities c
  WHERE c.id = p_community_id;

  IF v_creator_id IS NULL THEN
    SELECT cm.user_id
    INTO v_creator_id
    FROM public.community_members cm
    WHERE cm.community_id = p_community_id
      AND cm.status = 'active'
      AND cm.role IN ('owner', 'admin')
    ORDER BY CASE WHEN cm.role = 'owner' THEN 0 ELSE 1 END
    LIMIT 1;
  END IF;

  RETURN v_creator_id IS NOT NULL
    AND private.vyom_users_same_age_bracket_v1(p_user_id, v_creator_id);
END;
$$;

REVOKE ALL ON FUNCTION
  private.vyom_community_user_age_compatible_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION
  private.vyom_community_user_age_compatible_v1(uuid, uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION private.vyom_guard_community_age_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_TABLE_NAME = 'community_members' THEN
    IF TG_OP = 'UPDATE'
       AND NEW.community_id = OLD.community_id
       AND NEW.user_id = OLD.user_id
       AND NEW.status <> 'active' THEN
      RETURN NEW;
    END IF;
    IF NOT private.vyom_community_user_age_compatible_v1(
      NEW.community_id,
      NEW.user_id
    ) THEN
      RAISE EXCEPTION 'Community membership must be age-matched'
        USING ERRCODE = '42501';
    END IF;
  ELSIF TG_TABLE_NAME = 'community_join_requests' THEN
    IF TG_OP = 'UPDATE'
       AND NEW.community_id = OLD.community_id
       AND NEW.user_id = OLD.user_id
       AND NEW.invited_by IS NOT DISTINCT FROM OLD.invited_by THEN
      RETURN NEW;
    END IF;
    IF NOT private.vyom_community_user_age_compatible_v1(
      NEW.community_id,
      NEW.user_id
    ) OR (
      NEW.invited_by IS NOT NULL
      AND NOT private.vyom_users_same_age_bracket_v1(
        NEW.invited_by,
        NEW.user_id
      )
    ) THEN
      RAISE EXCEPTION 'Community requests must be age-matched'
        USING ERRCODE = '42501';
    END IF;
  ELSIF TG_TABLE_NAME = 'community_posts' THEN
    IF NOT private.vyom_user_is_eligible_member_v1(NEW.user_id)
       OR (
         NEW.community_id IS NOT NULL
         AND NOT private.vyom_community_user_age_compatible_v1(
           NEW.community_id,
           NEW.user_id
         )
       ) THEN
      RAISE EXCEPTION 'Community posts must be age-matched'
        USING ERRCODE = '42501';
    END IF;
  ELSIF TG_TABLE_NAME = 'community_messages' THEN
    IF NOT private.vyom_community_user_age_compatible_v1(
      NEW.community_id,
      NEW.sender_id
    ) THEN
      RAISE EXCEPTION 'Community messages must be age-matched'
        USING ERRCODE = '42501';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_community_age_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_community_member_age_guard_v1
  ON public.community_members;
CREATE TRIGGER vyom_community_member_age_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.community_members
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_community_age_v1();

DROP TRIGGER IF EXISTS vyom_community_join_request_age_guard_v1
  ON public.community_join_requests;
CREATE TRIGGER vyom_community_join_request_age_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.community_join_requests
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_community_age_v1();

DROP TRIGGER IF EXISTS vyom_community_post_age_guard_v1
  ON public.community_posts;
CREATE TRIGGER vyom_community_post_age_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.community_posts
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_community_age_v1();

DROP TRIGGER IF EXISTS vyom_community_message_age_guard_v1
  ON public.community_messages;
CREATE TRIGGER vyom_community_message_age_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.community_messages
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_community_age_v1();

DROP POLICY IF EXISTS community_posts_adult_access_guard_v1
  ON public.community_posts;
CREATE POLICY community_posts_adult_access_guard_v1
  ON public.community_posts AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      user_id
    )
    AND (
      community_id IS NULL
      OR private.vyom_community_user_age_compatible_v1(
        community_id,
        (SELECT auth.uid())
      )
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND user_id = (SELECT auth.uid())
    AND (
      community_id IS NULL
      OR private.vyom_community_user_age_compatible_v1(
        community_id,
        (SELECT auth.uid())
      )
    )
  );

DROP POLICY IF EXISTS community_members_adult_access_guard_v1
  ON public.community_members;
CREATE POLICY community_members_adult_access_guard_v1
  ON public.community_members AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      user_id
    )
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      (SELECT auth.uid())
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND user_id = (SELECT auth.uid())
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      (SELECT auth.uid())
    )
  );

DROP POLICY IF EXISTS community_join_requests_adult_access_guard_v1
  ON public.community_join_requests;
CREATE POLICY community_join_requests_adult_access_guard_v1
  ON public.community_join_requests AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      user_id
    )
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      (SELECT auth.uid())
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      user_id
    )
    AND (
      (
        request_type = 'application'
        AND user_id = (SELECT auth.uid())
      )
      OR (
        request_type = 'invitation'
        AND invited_by = (SELECT auth.uid())
        AND private.vyom_users_same_age_bracket_v1(
          invited_by,
          user_id
        )
      )
    )
  );

DROP POLICY IF EXISTS community_messages_adult_access_guard_v1
  ON public.community_messages;
CREATE POLICY community_messages_adult_access_guard_v1
  ON public.community_messages AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      sender_id
    )
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      (SELECT auth.uid())
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND sender_id = (SELECT auth.uid())
    AND private.vyom_community_user_age_compatible_v1(
      community_id,
      (SELECT auth.uid())
    )
  );

CREATE OR REPLACE FUNCTION private.vyom_users_socially_compatible_v1(
  p_user_a uuid,
  p_user_b uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_a_is_legacy_barg boolean := false;
  v_b_is_legacy_barg boolean := false;
BEGIN
  IF p_user_a IS NULL OR p_user_b IS NULL OR p_user_a = p_user_b THEN
    RETURN false;
  END IF;

  IF private.vyom_users_same_age_bracket_v1(p_user_a, p_user_b) THEN
    RETURN true;
  END IF;

  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = p_user_a
      AND p.barg_user_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p.id)
  )
  INTO v_a_is_legacy_barg;

  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = p_user_b
      AND p.barg_user_id IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p.id)
  )
  INTO v_b_is_legacy_barg;

  RETURN (
    private.vyom_user_is_adult_v1(p_user_a) AND v_b_is_legacy_barg
  ) OR (
    private.vyom_user_is_adult_v1(p_user_b) AND v_a_is_legacy_barg
  );
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_users_socially_compatible_v1(uuid, uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION private.vyom_users_socially_compatible_v1(uuid, uuid)
  TO authenticated;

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
  v_other_is_legacy_barg boolean := false;
BEGIN
  IF v_user_id IS NULL OR p_other_user_id IS NULL
     OR p_other_user_id = v_user_id
     OR NOT private.vyom_user_is_eligible_member_v1(v_user_id)
     OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
    RETURN false;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_user_id
  ) OR NOT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = p_other_user_id
      AND COALESCE(p.is_suspended, false) = false
  ) THEN
    RETURN false;
  END IF;

  SELECT (
    p.barg_user_id IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p.id)
  )
  INTO v_other_is_legacy_barg
  FROM public.profiles p
  WHERE p.id = p_other_user_id;

  IF v_other_is_legacy_barg THEN
    IF NOT private.vyom_user_is_adult_v1(v_user_id) THEN
      RETURN false;
    END IF;
  ELSIF NOT private.vyom_users_same_age_bracket_v1(
    v_user_id,
    p_other_user_id
  ) THEN
    RETURN false;
  END IF;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_user_private
  FROM public.profiles p
  WHERE p.id = v_user_id;

  SELECT COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      )
  INTO v_other_private
  FROM public.profiles p
  WHERE p.id = p_other_user_id;

  IF NOT v_user_private AND NOT v_other_private THEN
    RETURN true;
  END IF;

  RETURN EXISTS (
    SELECT 1
    FROM public.friend_requests fr
    WHERE fr.status = 'accepted'
      AND (
        (fr.requester_id = v_user_id
          AND fr.recipient_id = p_other_user_id)
        OR
        (fr.requester_id = p_other_user_id
          AND fr.recipient_id = v_user_id)
      )
  );
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_can_message_user_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_message_user_v1(uuid)
  TO authenticated;

DROP POLICY IF EXISTS messages_adult_access_guard_v1 ON public.messages;
DROP POLICY IF EXISTS messages_eligible_member_age_guard_v1
  ON public.messages;
CREATE POLICY messages_eligible_member_age_guard_v1
  ON public.messages AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      sender_id
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_same_age_bracket_v1(
      (SELECT auth.uid()),
      sender_id
    )
  );

CREATE OR REPLACE FUNCTION private.vyom_guard_social_pair_age_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.vyom_users_socially_compatible_v1(
    NEW.requester_id,
    NEW.recipient_id
  ) THEN
    RAISE EXCEPTION 'Connections must be age-matched'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_social_pair_age_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_friend_request_age_bracket_guard_v1
  ON public.friend_requests;
CREATE TRIGGER vyom_friend_request_age_bracket_guard_v1
  BEFORE INSERT OR UPDATE OF requester_id, recipient_id
  ON public.friend_requests
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_social_pair_age_v1();

DROP POLICY IF EXISTS friend_requests_adult_access_guard_v1
  ON public.friend_requests;
CREATE POLICY friend_requests_adult_access_guard_v1
  ON public.friend_requests AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_socially_compatible_v1(
      requester_id,
      recipient_id
    )
    AND (
      requester_id = (SELECT auth.uid())
      OR recipient_id = (SELECT auth.uid())
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND private.vyom_users_socially_compatible_v1(
      requester_id,
      recipient_id
    )
    AND (
      requester_id = (SELECT auth.uid())
      OR recipient_id = (SELECT auth.uid())
    )
  );

CREATE OR REPLACE FUNCTION private.vyom_guard_user_follow_age_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_target_id uuid;
BEGIN
  IF NEW.target_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    v_target_id := NEW.target_id::uuid;
    IF NOT private.vyom_users_socially_compatible_v1(
      NEW.follower_id,
      v_target_id
    ) THEN
      RAISE EXCEPTION 'Follows must be age-matched'
        USING ERRCODE = '42501';
    END IF;
  ELSIF pg_catalog.left(NEW.target_id, 5) <> 'barg_'
     OR NOT private.vyom_user_is_adult_v1(NEW.follower_id) THEN
    RAISE EXCEPTION 'This profile is not available for age-matched follows'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_user_follow_age_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_user_follow_age_bracket_guard_v1
  ON public.user_follows;
CREATE TRIGGER vyom_user_follow_age_bracket_guard_v1
  BEFORE INSERT OR UPDATE OF follower_id, target_id
  ON public.user_follows
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_user_follow_age_v1();

DROP POLICY IF EXISTS user_follows_adult_access_guard_v1
  ON public.user_follows;
CREATE POLICY user_follows_adult_access_guard_v1
  ON public.user_follows AS RESTRICTIVE
  FOR ALL TO authenticated
  USING (
    private.vyom_current_user_is_eligible_member_v1()
    AND (
      follower_id = (SELECT auth.uid())
      OR (
        private.vyom_users_socially_compatible_v1(
          (SELECT auth.uid()),
          follower_id
        )
        AND private.vyom_users_socially_compatible_v1(
          (SELECT auth.uid()),
          CASE
            WHEN target_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
              THEN target_id::uuid
            ELSE NULL::uuid
          END
        )
      )
    )
  )
  WITH CHECK (
    private.vyom_current_user_is_eligible_member_v1()
    AND follower_id = (SELECT auth.uid())
  );

CREATE OR REPLACE FUNCTION private.vyom_guard_call_adult_only_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.vyom_user_is_adult_v1(NEW.caller_id)
     OR NOT private.vyom_user_is_adult_v1(NEW.receiver_id) THEN
    RAISE EXCEPTION 'Calling is available to adults only'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.vyom_guard_call_adult_only_v1()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS vyom_calls_adult_only_guard_v1 ON public.calls;
CREATE TRIGGER vyom_calls_adult_only_guard_v1
  BEFORE INSERT OR UPDATE
  ON public.calls
  FOR EACH ROW
  EXECUTE FUNCTION private.vyom_guard_call_adult_only_v1();

COMMIT;

NOTIFY pgrst, 'reload schema';

-- Ensure every BARG profile has a canonical public.profiles row, sync non-zero
-- follower/following counts bidirectionally, expose get_barg_profiles_v1 so
-- clients receive canonical UUIDs + counts despite profiles RLS, and allow
-- Connect + Message + Follow on legacy BARG profiles.

-- 1) Backfill barg_followers_count / barg_follows_count from profiles -> barg_profiles
UPDATE public.barg_profiles bp
SET
  barg_followers_count = COALESCE(bp.barg_followers_count, p.barg_followers_count),
  barg_follows_count = COALESCE(bp.barg_follows_count, p.barg_follows_count),
  avatar_url = COALESCE(NULLIF(bp.avatar_url, ''), NULLIF(p.avatar_url, '')),
  avatar_urls = CASE
    WHEN bp.avatar_urls IS NULL OR cardinality(bp.avatar_urls) = 0
      THEN p.avatar_urls
    ELSE bp.avatar_urls
  END
FROM public.profiles p
WHERE p.barg_user_id IS NOT NULL
  AND (
    p.barg_user_id = bp.barg_user_id
    OR (
      bp.barg_username IS NOT NULL
      AND lower(p.barg_username) = lower(bp.barg_username)
    )
    OR p.id = bp.barg_id
  );

-- 2) Ensure every public.barg_profiles row has a canonical row in public.profiles
INSERT INTO public.profiles (
  id,
  first_name,
  full_name,
  bio,
  avatar_url,
  avatar_urls,
  is_verified,
  is_private,
  is_suspended,
  profile_type,
  barg_user_id,
  barg_username,
  barg_followers_count,
  barg_follows_count,
  created_at,
  updated_at
)
SELECT
  bp.barg_id,
  COALESCE(NULLIF(btrim(bp.first_name), ''), NULLIF(btrim(bp.full_name), ''), NULLIF(btrim(bp.barg_full_name), ''), bp.barg_username, 'Member'),
  COALESCE(NULLIF(btrim(bp.full_name), ''), NULLIF(btrim(bp.barg_full_name), ''), NULLIF(btrim(bp.first_name), ''), bp.barg_username, 'Member'),
  bp.barg_biography,
  bp.avatar_url,
  COALESCE(bp.avatar_urls, CASE WHEN bp.avatar_url IS NOT NULL AND bp.avatar_url <> '' THEN ARRAY[bp.avatar_url] ELSE '{}'::text[] END),
  COALESCE(bp.barg_is_verified, false),
  COALESCE(bp.barg_is_private, false),
  false,
  'real_user',
  bp.barg_user_id,
  bp.barg_username,
  COALESCE(bp.barg_followers_count, 0),
  COALESCE(bp.barg_follows_count, 0),
  COALESCE(bp.barg_created_at, now()),
  COALESCE(bp.barg_updated_at, now())
FROM public.barg_profiles bp
WHERE NOT EXISTS (
  SELECT 1
  FROM public.profiles p
  WHERE p.id = bp.barg_id
     OR (bp.barg_user_id IS NOT NULL AND p.barg_user_id = bp.barg_user_id)
     OR (bp.barg_username IS NOT NULL AND lower(p.barg_username) = lower(bp.barg_username))
)
ON CONFLICT (id) DO NOTHING;

-- 3) Legacy synced BARG profiles without auth.users should match barg_is_private (public)
UPDATE public.profiles p
SET is_private = COALESCE(bp.barg_is_private, false)
FROM public.barg_profiles bp
WHERE (
    p.id = bp.barg_id
    OR (bp.barg_user_id IS NOT NULL AND p.barg_user_id = bp.barg_user_id)
    OR (bp.barg_username IS NOT NULL AND lower(p.barg_username) = lower(bp.barg_username))
  )
  AND NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p.id)
  AND p.is_private IS DISTINCT FROM COALESCE(bp.barg_is_private, false);

-- 4) RPC to fetch BARG profiles enriched with canonical profiles.id and counts
CREATE OR REPLACE FUNCTION public.get_barg_profiles_v1(p_limit integer DEFAULT 50)
RETURNS TABLE (
  barg_id uuid,
  canonical_profile_id uuid,
  full_name text,
  first_name text,
  avatar_url text,
  avatar_urls text[],
  barg_user_id text,
  barg_username text,
  barg_profile_url text,
  barg_full_name text,
  barg_biography text,
  barg_followers_count bigint,
  barg_follows_count bigint,
  barg_posts_count integer,
  barg_is_private boolean,
  barg_is_verified boolean,
  barg_synced_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    bp.barg_id,
    p.id AS canonical_profile_id,
    COALESCE(NULLIF(bp.full_name, ''), p.full_name) AS full_name,
    COALESCE(NULLIF(bp.first_name, ''), p.first_name) AS first_name,
    COALESCE(NULLIF(bp.avatar_url, ''), p.avatar_url) AS avatar_url,
    CASE
      WHEN bp.avatar_urls IS NOT NULL AND cardinality(bp.avatar_urls) > 0 THEN bp.avatar_urls
      ELSE p.avatar_urls
    END AS avatar_urls,
    COALESCE(NULLIF(bp.barg_user_id, ''), p.barg_user_id) AS barg_user_id,
    COALESCE(NULLIF(bp.barg_username, ''), p.barg_username) AS barg_username,
    bp.barg_profile_url,
    bp.barg_full_name,
    COALESCE(NULLIF(bp.barg_biography, ''), p.bio) AS barg_biography,
    GREATEST(
      COALESCE(bp.barg_followers_count, 0)::bigint,
      COALESCE(p.barg_followers_count, 0)::bigint,
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.target_id = p.id::text
           OR (bp.barg_user_id IS NOT NULL AND uf.target_id = ('barg_' || bp.barg_user_id))
      )
    ) AS barg_followers_count,
    GREATEST(
      COALESCE(bp.barg_follows_count, 0)::bigint,
      COALESCE(p.barg_follows_count, 0)::bigint,
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.follower_id = p.id
      )
    ) AS barg_follows_count,
    bp.barg_posts_count,
    COALESCE(bp.barg_is_private, false) AS barg_is_private,
    COALESCE(bp.barg_is_verified, false) AS barg_is_verified,
    bp.barg_synced_at
  FROM public.barg_profiles bp
  LEFT JOIN LATERAL (
    SELECT pr.*
    FROM public.profiles pr
    WHERE pr.id = bp.barg_id
       OR (bp.barg_user_id IS NOT NULL AND pr.barg_user_id = bp.barg_user_id)
       OR (bp.barg_username IS NOT NULL AND lower(pr.barg_username) = lower(bp.barg_username))
    ORDER BY (pr.id = bp.barg_id) DESC
    LIMIT 1
  ) p ON true
  WHERE auth.uid() IS NOT NULL
    AND COALESCE(bp.barg_is_private, false) = false
    AND COALESCE(bp.barg_is_restricted_profile, false) = false
  ORDER BY bp.barg_synced_at DESC NULLS LAST, bp.barg_id ASC
  LIMIT GREATEST(1, LEAST(COALESCE(p_limit, 50), 200));
$$;

REVOKE ALL ON FUNCTION public.get_barg_profiles_v1(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_barg_profiles_v1(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_barg_profiles_v1(integer) TO service_role;

-- 5) Update get_follow_stats_v1 to check both profiles and barg_profiles
CREATE OR REPLACE FUNCTION public.get_follow_stats_v1(p_target_id text)
RETURNS TABLE(followers bigint, following bigint)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH target_profile AS (
    SELECT
      p.id AS profile_id,
      p.barg_user_id,
      COALESCE(p.barg_followers_count, 0)::bigint AS barg_followers,
      COALESCE(p.barg_follows_count, 0)::bigint AS barg_following
    FROM public.profiles p
    WHERE p.id::text = p_target_id
       OR (p.barg_user_id IS NOT NULL AND ('barg_' || p.barg_user_id) = p_target_id)
    LIMIT 1
  ),
  target_barg AS (
    SELECT
      COALESCE(bp.barg_followers_count, 0)::bigint AS bp_followers,
      COALESCE(bp.barg_follows_count, 0)::bigint AS bp_following
    FROM public.barg_profiles bp
    WHERE bp.barg_id::text = p_target_id
       OR (bp.barg_user_id IS NOT NULL AND ('barg_' || bp.barg_user_id) = p_target_id)
       OR bp.barg_id::text = (SELECT tp.profile_id::text FROM target_profile tp)
       OR (bp.barg_user_id IS NOT NULL AND bp.barg_user_id = (SELECT tp.barg_user_id FROM target_profile tp))
    LIMIT 1
  )
  SELECT
    GREATEST(
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.target_id = p_target_id
           OR uf.target_id = (SELECT tp.profile_id::text FROM target_profile tp)
           OR (
             (SELECT tp.barg_user_id FROM target_profile tp) IS NOT NULL
             AND uf.target_id = ('barg_' || (SELECT tp.barg_user_id FROM target_profile tp))
           )
      ),
      COALESCE((SELECT tp.barg_followers FROM target_profile tp), 0),
      COALESCE((SELECT tb.bp_followers FROM target_barg tb), 0)
    ) AS followers,
    GREATEST(
      (
        SELECT pg_catalog.count(*)
        FROM public.user_follows uf
        WHERE uf.follower_id::text = p_target_id
           OR uf.follower_id::text = (SELECT tp.profile_id::text FROM target_profile tp)
      ),
      COALESCE((SELECT tp.barg_following FROM target_profile tp), 0),
      COALESCE((SELECT tb.bp_following FROM target_barg tb), 0)
    ) AS following
  WHERE auth.uid() IS NOT NULL
    AND nullif(pg_catalog.btrim(p_target_id), '') IS NOT NULL;
$$;

-- 6) Allow messaging legacy non-auth BARG profiles when caller is eligible adult
CREATE OR REPLACE FUNCTION public.vyom_can_message_user_v1(p_other_user_id uuid)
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
     OR NOT private.vyom_user_is_adult_v1(v_user_id)
     OR public.vyom_pair_is_blocked_v1(p_other_user_id) THEN
    RETURN false;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = v_user_id
  ) OR NOT EXISTS (
    SELECT 1 FROM public.profiles p WHERE p.id = p_other_user_id AND COALESCE(p.is_suspended, false) = false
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

  IF NOT v_other_is_legacy_barg
     AND NOT private.vyom_user_is_adult_v1(p_other_user_id) THEN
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

-- 7) Allow send_friend_request to connect + follow + open conversation for BARG profiles
CREATE OR REPLACE FUNCTION public.send_friend_request(p_recipient_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_my_id uuid := auth.uid();
  v_request_id uuid;
  v_reverse_id uuid;
  v_conv_id text;
  v_is_private boolean := false;
  v_recipient_has_auth boolean := false;
  v_is_barg_profile boolean := false;
BEGIN
  IF v_my_id IS NULL THEN
    RAISE EXCEPTION 'Authentication is required'
      USING ERRCODE = '42501';
  END IF;
  IF p_recipient_id IS NULL OR p_recipient_id = v_my_id THEN
    RAISE EXCEPTION 'A different recipient is required'
      USING ERRCODE = '22023';
  END IF;

  PERFORM public.vyom_lock_user_pair_v1(v_my_id, p_recipient_id);

  IF public.vyom_pair_is_blocked_v1(p_recipient_id) THEN
    RAISE EXCEPTION 'This connection request is not allowed'
      USING ERRCODE = '42501';
  END IF;

  SELECT
    COALESCE(p.is_private, false)
      OR EXISTS (
        SELECT 1
        FROM public.profile_visibility pv
        WHERE pv.user_id = p.id
          AND pv.profile_visibility = 'private'
      ),
    (p.barg_user_id IS NOT NULL)
  INTO v_is_private, v_is_barg_profile
  FROM public.profiles p
  WHERE p.id = p_recipient_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Recipient profile does not exist'
      USING ERRCODE = 'P0002';
  END IF;

  SELECT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = p_recipient_id)
  INTO v_recipient_has_auth;

  -- Legacy/synced BARG profiles without an auth.users row: friend_requests
  -- references profiles(id), so we can record an accepted connection, follow
  -- them in user_follows, and open a conversation cleanly.
  IF NOT v_recipient_has_auth THEN
    IF v_is_barg_profile THEN
      INSERT INTO public.friend_requests (requester_id, recipient_id, status)
      VALUES (v_my_id, p_recipient_id, 'accepted')
      ON CONFLICT (requester_id, recipient_id)
      DO UPDATE SET
        status = 'accepted',
        updated_at = pg_catalog.now()
      RETURNING id INTO v_request_id;

      v_conv_id := public.vyom_get_or_create_conversation(p_recipient_id);
    END IF;

    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES (v_my_id, p_recipient_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', v_request_id,
      'status', 'accepted',
      'is_private', false,
      'conversation_id', v_conv_id,
      'follow_only', (NOT v_is_barg_profile)
    );
  END IF;

  IF NOT v_is_private THEN
    INSERT INTO public.friend_requests (requester_id, recipient_id, status)
    VALUES (v_my_id, p_recipient_id, 'accepted')
    ON CONFLICT (requester_id, recipient_id)
    DO UPDATE SET
      status = 'accepted',
      updated_at = pg_catalog.now()
    RETURNING id INTO v_request_id;

    v_conv_id := public.vyom_get_or_create_conversation(p_recipient_id);

    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES
      (v_my_id, p_recipient_id::text),
      (p_recipient_id, v_my_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', v_request_id,
      'status', 'accepted',
      'is_private', false,
      'conversation_id', v_conv_id
    );
  END IF;

  SELECT fr.id
  INTO v_reverse_id
  FROM public.friend_requests fr
  WHERE fr.requester_id = p_recipient_id
    AND fr.recipient_id = v_my_id
    AND fr.status = 'pending'
  LIMIT 1;

  IF v_reverse_id IS NOT NULL THEN
    UPDATE public.friend_requests
    SET status = 'accepted',
        updated_at = pg_catalog.now()
    WHERE id = v_reverse_id
      AND recipient_id = v_my_id
      AND status = 'pending';

    IF NOT FOUND THEN
      RAISE EXCEPTION 'Pending connect request is no longer available'
        USING ERRCODE = '40001';
    END IF;

    v_conv_id := public.vyom_get_or_create_conversation(p_recipient_id);
    INSERT INTO public.user_follows (follower_id, target_id)
    VALUES
      (v_my_id, p_recipient_id::text),
      (p_recipient_id, v_my_id::text)
    ON CONFLICT (follower_id, target_id) DO NOTHING;

    RETURN jsonb_build_object(
      'request_id', v_reverse_id,
      'status', 'accepted',
      'is_private', true,
      'conversation_id', v_conv_id
    );
  END IF;

  INSERT INTO public.friend_requests (requester_id, recipient_id, status)
  VALUES (v_my_id, p_recipient_id, 'pending')
  ON CONFLICT (requester_id, recipient_id)
  DO UPDATE SET
    status = CASE
      WHEN public.friend_requests.status = 'accepted' THEN 'accepted'
      ELSE 'pending'
    END,
    updated_at = pg_catalog.now()
  RETURNING id INTO v_request_id;

  RETURN jsonb_build_object(
    'request_id', v_request_id,
    'status', 'pending',
    'is_private', true,
    'conversation_id', NULL
  );
END;
$$;

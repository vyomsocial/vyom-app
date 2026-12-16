-- P1 remediation: constrain public/Circle post semantics and make chat media
-- message retries idempotent. This migration is intentionally not deployed.

DO $$
DECLARE
  invalid_post_count bigint;
  invalid_private_count bigint;
  duplicate_client_key_count bigint;
  existing_private_type text;
  existing_client_message_id_type text;
BEGIN
  IF to_regclass('public.community_posts') IS NULL THEN
    RAISE EXCEPTION 'public.community_posts is missing; verify the base schema before remediation';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'community_posts'
      AND column_name = 'community_id'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'community_posts'
      AND column_name = 'visibility'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'community_posts'
      AND column_name = 'user_id'
  ) THEN
    RAISE EXCEPTION 'community_posts is missing required community_id, visibility, or user_id columns';
  END IF;

  IF to_regclass('public.messages') IS NULL THEN
    RAISE EXCEPTION 'public.messages is missing; verify the base schema before remediation';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'messages'
      AND column_name = 'conversation_id'
  ) OR NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'messages'
      AND column_name = 'sender_id'
  ) THEN
    RAISE EXCEPTION 'messages is missing required conversation_id or sender_id columns';
  END IF;

  IF to_regprocedure('public.is_current_member_active()') IS NULL
     OR to_regprocedure('public.is_community_member(uuid)') IS NULL THEN
    RAISE EXCEPTION 'Required community authorization functions are missing';
  END IF;

  SELECT data_type INTO existing_private_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'community_posts'
    AND column_name = 'is_private';
  IF existing_private_type IS NOT NULL AND existing_private_type <> 'boolean' THEN
    RAISE EXCEPTION 'community_posts.is_private exists but is not boolean';
  END IF;
  IF existing_private_type = 'boolean' THEN
    EXECUTE 'SELECT count(*) FROM public.community_posts WHERE is_private IS NULL'
      INTO invalid_private_count;
    IF invalid_private_count > 0 THEN
      RAISE EXCEPTION
        'community_posts has % null is_private values; inspect and explicitly reconcile before applying this migration',
        invalid_private_count;
    END IF;
  END IF;

  SELECT data_type INTO existing_client_message_id_type
  FROM information_schema.columns
  WHERE table_schema = 'public' AND table_name = 'messages'
    AND column_name = 'client_message_id';
  IF existing_client_message_id_type IS NOT NULL
     AND existing_client_message_id_type <> 'uuid' THEN
    RAISE EXCEPTION 'messages.client_message_id exists but is not uuid';
  END IF;
  IF existing_client_message_id_type = 'uuid' THEN
    EXECUTE $query$
      SELECT count(*) FROM (
        SELECT conversation_id, sender_id, client_message_id
        FROM public.messages
        WHERE client_message_id IS NOT NULL
        GROUP BY conversation_id, sender_id, client_message_id
        HAVING count(*) > 1
      ) duplicate_keys
    $query$ INTO duplicate_client_key_count;
    IF duplicate_client_key_count > 0 THEN
      RAISE EXCEPTION
        'messages has % duplicate client idempotency keys; inspect and explicitly reconcile before applying this migration',
        duplicate_client_key_count;
    END IF;
  END IF;

  EXECUTE $query$
    SELECT count(*)
    FROM public.community_posts
    WHERE NOT COALESCE(
      (community_id IS NULL AND visibility = 'public')
      OR (community_id IS NOT NULL AND visibility = 'circle'),
      false
    )
  $query$ INTO invalid_post_count;

  IF invalid_post_count > 0 THEN
    RAISE EXCEPTION
      'community_posts has % rows outside the public/Circle invariant; inspect and explicitly reconcile before applying this migration',
      invalid_post_count;
  END IF;
END;
$$;

-- Keep private as an orthogonal author privacy flag, not a third visibility
-- mode. Existing private rows are never rewritten by this migration.
ALTER TABLE public.community_posts
  ADD COLUMN IF NOT EXISTS is_private boolean NOT NULL DEFAULT false;
ALTER TABLE public.community_posts
  ALTER COLUMN is_private SET DEFAULT false,
  ALTER COLUMN is_private SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.community_posts'::regclass
      AND conname = 'community_posts_visibility_community_invariant_v1'
  ) THEN
    ALTER TABLE public.community_posts
      ADD CONSTRAINT community_posts_visibility_community_invariant_v1
      CHECK (
        COALESCE(
          (community_id IS NULL AND visibility = 'public')
          OR (community_id IS NOT NULL AND visibility = 'circle'),
          false
        )
      ) NOT VALID;
  END IF;
END;
$$;

ALTER TABLE public.community_posts
  VALIDATE CONSTRAINT community_posts_visibility_community_invariant_v1;

-- Restrictive guards ensure no permissive legacy policy can bypass the
-- public/Circle and privacy visibility rules.
DROP POLICY IF EXISTS community_posts_visibility_read_guard_v1
  ON public.community_posts;
CREATE POLICY community_posts_visibility_read_guard_v1
  ON public.community_posts
  AS RESTRICTIVE
  FOR SELECT TO public
  USING (
    (
      community_id IS NULL
      AND visibility = 'public'
      AND (is_private IS NOT TRUE OR user_id = (SELECT auth.uid()))
    )
    OR
    (
      community_id IS NOT NULL
      AND visibility = 'circle'
      AND public.is_community_member(community_id)
      AND (is_private IS NOT TRUE OR user_id = (SELECT auth.uid()))
    )
  );

DROP POLICY IF EXISTS "Members can create their own community posts"
  ON public.community_posts;
CREATE POLICY "Members can create their own community posts"
  ON public.community_posts
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND public.is_current_member_active()
    AND COALESCE(
      (community_id IS NULL AND visibility = 'public')
      OR (
        community_id IS NOT NULL
        AND visibility = 'circle'
        AND public.is_community_member(community_id)
      ),
      false
    )
  );

DROP POLICY IF EXISTS community_posts_visibility_insert_guard_v1
  ON public.community_posts;
CREATE POLICY community_posts_visibility_insert_guard_v1
  ON public.community_posts
  AS RESTRICTIVE
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND public.is_current_member_active()
    AND COALESCE(
      (community_id IS NULL AND visibility = 'public')
      OR (
        community_id IS NOT NULL
        AND visibility = 'circle'
        AND public.is_community_member(community_id)
      ),
      false
    )
  );

DROP POLICY IF EXISTS community_posts_visibility_update_guard_v1
  ON public.community_posts;
CREATE POLICY community_posts_visibility_update_guard_v1
  ON public.community_posts
  AS RESTRICTIVE
  FOR UPDATE TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    AND COALESCE(
      (community_id IS NULL AND visibility = 'public')
      OR (
        community_id IS NOT NULL
        AND visibility = 'circle'
        AND public.is_community_member(community_id)
      ),
      false
    )
  )
  WITH CHECK (
    user_id = (SELECT auth.uid())
    AND COALESCE(
      (community_id IS NULL AND visibility = 'public')
      OR (
        community_id IS NOT NULL
        AND visibility = 'circle'
        AND public.is_community_member(community_id)
      ),
      false
    )
  );

-- A nullable key preserves legacy messages. For new media messages, uniqueness
-- is scoped to sender + conversation and prevents duplicate retry inserts.
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS client_message_id uuid;

CREATE UNIQUE INDEX IF NOT EXISTS messages_client_idempotency_v1
  ON public.messages (conversation_id, sender_id, client_message_id)
  WHERE client_message_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.nearby_community_posts_v1(
  p_radius_km double precision DEFAULT 50,
  p_limit integer DEFAULT 100
)
RETURNS TABLE(post jsonb, distance_km double precision)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  WITH origin AS (
    SELECT latitude, longitude
    FROM public.vyom_user_locations
    WHERE user_id = (SELECT auth.uid())
      AND (SELECT auth.uid()) IS NOT NULL
  ),
  candidates AS (
    SELECT
      to_jsonb(c) AS post_row,
      6371 * 2 * asin(least(1::double precision, sqrt(
        power(sin(radians(o.latitude - l.latitude) / 2), 2)
        + cos(radians(l.latitude)) * cos(radians(o.latitude))
        * power(sin(radians(o.longitude - l.longitude) / 2), 2)
      ))) AS distance_km
    FROM public.community_posts AS c
    JOIN public.vyom_user_locations AS l
      ON l.user_id::text = to_jsonb(c)->>'user_id'
    JOIN public.profiles AS p
      ON l.user_id::text = to_jsonb(p)->>'id'
    CROSS JOIN origin AS o
    WHERE c.community_id IS NULL
      AND c.visibility = 'public'
      AND c.is_private IS NOT TRUE
      AND coalesce((to_jsonb(p)->>'is_incognito')::boolean, false) = false
      AND coalesce((to_jsonb(p)->>'is_suspended')::boolean, false) = false
      AND NOT EXISTS (
        SELECT 1
        FROM public.explore_user_controls ctrl
        WHERE ctrl.control = 'block'
          AND (
            (ctrl.user_id = (SELECT auth.uid()) AND ctrl.target_user_id = l.user_id)
            OR (ctrl.target_user_id = (SELECT auth.uid()) AND ctrl.user_id = l.user_id)
          )
      )
  )
  SELECT
    jsonb_strip_nulls(jsonb_build_object(
      'id', post_row->'id',
      'user_id', post_row->'user_id',
      'author_name', post_row->'author_name',
      'author_avatar', post_row->'author_avatar',
      'circle_name', post_row->'circle_name',
      'title', post_row->'title',
      'content', post_row->'content',
      'media_url', post_row->'media_url',
      'tags', post_row->'tags',
      'likes_count', post_row->'likes_count',
      'comments_count', post_row->'comments_count',
      'created_at', post_row->'created_at'
    )),
    candidates.distance_km
  FROM candidates
  WHERE candidates.distance_km <= p_radius_km
    AND p_radius_km > 0
    AND p_radius_km <= 200
  ORDER BY candidates.distance_km
  LIMIT least(greatest(p_limit, 1), 200);
$$;

NOTIFY pgrst, 'reload schema';

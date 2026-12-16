ALTER TABLE public.vyom_reels
  ADD COLUMN IF NOT EXISTS likes_count integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS comments_count integer NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS public.vyom_reel_likes (
  reel_id uuid NOT NULL REFERENCES public.vyom_reels(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (reel_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.vyom_reel_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reel_id uuid NOT NULL REFERENCES public.vyom_reels(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  content text NOT NULL CHECK (
    pg_catalog.char_length(pg_catalog.btrim(content)) BETWEEN 1 AND 2000
  ),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now()
);

CREATE INDEX IF NOT EXISTS vyom_reel_comments_reel_created_idx
  ON public.vyom_reel_comments (reel_id, created_at);

ALTER TABLE public.vyom_reel_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.vyom_reel_comments ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.vyom_reel_likes
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON TABLE public.vyom_reel_comments
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.vyom_reel_likes TO authenticated;
GRANT ALL ON TABLE public.vyom_reel_likes, public.vyom_reel_comments
  TO service_role;

DROP POLICY IF EXISTS vyom_reel_likes_select_own_v1
  ON public.vyom_reel_likes;
CREATE POLICY vyom_reel_likes_select_own_v1
  ON public.vyom_reel_likes
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

CREATE OR REPLACE FUNCTION public.vyom_sync_reel_engagement_count_v1()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_reel_id uuid;
  v_delta integer;
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_reel_id := NEW.reel_id;
    v_delta := 1;
  ELSE
    v_reel_id := OLD.reel_id;
    v_delta := -1;
  END IF;

  IF TG_TABLE_NAME = 'vyom_reel_likes' THEN
    UPDATE public.vyom_reels
    SET likes_count = GREATEST(0, COALESCE(likes_count, 0) + v_delta)
    WHERE id = v_reel_id;
  ELSE
    UPDATE public.vyom_reels
    SET comments_count = GREATEST(0, COALESCE(comments_count, 0) + v_delta)
    WHERE id = v_reel_id;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS vyom_reel_likes_count_v1
  ON public.vyom_reel_likes;
CREATE TRIGGER vyom_reel_likes_count_v1
  AFTER INSERT OR DELETE ON public.vyom_reel_likes
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_sync_reel_engagement_count_v1();

DROP TRIGGER IF EXISTS vyom_reel_comments_count_v1
  ON public.vyom_reel_comments;
CREATE TRIGGER vyom_reel_comments_count_v1
  AFTER INSERT OR DELETE ON public.vyom_reel_comments
  FOR EACH ROW
  EXECUTE FUNCTION public.vyom_sync_reel_engagement_count_v1();

CREATE OR REPLACE FUNCTION public.vyom_can_interact_with_reel_v1(
  p_reel_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_video_reference text;
  v_media_id uuid;
BEGIN
  IF auth.uid() IS NULL
     OR NOT public.is_current_member_active()
     OR NOT private.vyom_current_user_is_adult_v1() THEN
    RETURN false;
  END IF;

  SELECT r.video_url
  INTO v_video_reference
  FROM public.vyom_reels r
  WHERE r.id = p_reel_id;

  IF NOT FOUND
     OR v_video_reference !~*
       '^r2://[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' THEN
    RETURN false;
  END IF;

  v_media_id := pg_catalog.split_part(v_video_reference, '/', 4)::uuid;
  RETURN public.vyom_can_read_media_asset_v1(v_media_id);
END;
$$;

REVOKE ALL ON FUNCTION public.vyom_can_interact_with_reel_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.vyom_can_interact_with_reel_v1(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.toggle_vyom_reel_like_v1(
  p_reel_id uuid,
  p_liked boolean
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_likes_count integer;
BEGIN
  IF v_user_id IS NULL OR p_liked IS NULL
     OR NOT public.vyom_can_interact_with_reel_v1(p_reel_id) THEN
    RAISE EXCEPTION 'Vibe reel is unavailable for this action'
      USING ERRCODE = '42501';
  END IF;

  PERFORM 1
  FROM public.vyom_reels r
  WHERE r.id = p_reel_id
  FOR UPDATE;

  IF p_liked THEN
    INSERT INTO public.vyom_reel_likes (reel_id, user_id)
    VALUES (p_reel_id, v_user_id)
    ON CONFLICT (reel_id, user_id) DO NOTHING;
  ELSE
    DELETE FROM public.vyom_reel_likes
    WHERE reel_id = p_reel_id
      AND user_id = v_user_id;
  END IF;

  SELECT COALESCE(r.likes_count, 0)
  INTO v_likes_count
  FROM public.vyom_reels r
  WHERE r.id = p_reel_id;

  RETURN jsonb_build_object(
    'liked', p_liked,
    'likes_count', v_likes_count
  );
END;
$$;

REVOKE ALL ON FUNCTION public.toggle_vyom_reel_like_v1(uuid, boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.toggle_vyom_reel_like_v1(uuid, boolean)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.fetch_vyom_reel_comments_v1(
  p_reel_id uuid
)
RETURNS TABLE (
  id uuid,
  user_id uuid,
  author_name text,
  content text,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT public.vyom_can_interact_with_reel_v1(p_reel_id) THEN
    RAISE EXCEPTION 'Vibe reel is unavailable for this action'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    c.id,
    c.user_id,
    COALESCE(
      NULLIF(pg_catalog.btrim(p.full_name), ''),
      NULLIF(pg_catalog.btrim(p.first_name), ''),
      'VYOM Member'
    ),
    c.content,
    c.created_at
  FROM public.vyom_reel_comments c
  JOIN public.profiles p ON p.id = c.user_id
  WHERE c.reel_id = p_reel_id
  ORDER BY c.created_at ASC
  LIMIT 100;
END;
$$;

REVOKE ALL ON FUNCTION public.fetch_vyom_reel_comments_v1(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fetch_vyom_reel_comments_v1(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.create_vyom_reel_comment_v1(
  p_reel_id uuid,
  p_content text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_content text := pg_catalog.btrim(p_content);
  v_comment public.vyom_reel_comments%ROWTYPE;
  v_author_name text;
BEGIN
  IF v_user_id IS NULL
     OR v_content IS NULL
     OR pg_catalog.char_length(v_content) NOT BETWEEN 1 AND 2000
     OR NOT public.vyom_can_interact_with_reel_v1(p_reel_id) THEN
    RAISE EXCEPTION 'Vibe reel comment is invalid or not permitted'
      USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.vyom_reel_comments (reel_id, user_id, content)
  VALUES (p_reel_id, v_user_id, v_content)
  RETURNING * INTO v_comment;

  SELECT COALESCE(
    NULLIF(pg_catalog.btrim(p.full_name), ''),
    NULLIF(pg_catalog.btrim(p.first_name), ''),
    'VYOM Member'
  )
  INTO v_author_name
  FROM public.profiles p
  WHERE p.id = v_user_id;

  RETURN jsonb_build_object(
    'id', v_comment.id,
    'reel_id', v_comment.reel_id,
    'user_id', v_comment.user_id,
    'author_name', COALESCE(v_author_name, 'VYOM Member'),
    'content', v_comment.content,
    'created_at', v_comment.created_at
  );
END;
$$;

REVOKE ALL ON FUNCTION public.create_vyom_reel_comment_v1(uuid, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_vyom_reel_comment_v1(uuid, text)
  TO authenticated;

NOTIFY pgrst, 'reload schema';

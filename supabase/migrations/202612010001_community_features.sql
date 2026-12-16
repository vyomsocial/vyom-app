ALTER TABLE public.community_polls
  ADD COLUMN IF NOT EXISTS post_id uuid
  REFERENCES public.community_posts(id) ON DELETE CASCADE;

CREATE UNIQUE INDEX IF NOT EXISTS community_polls_post_id_key
  ON public.community_polls (post_id)
  WHERE post_id IS NOT NULL;

GRANT SELECT, INSERT ON public.community_events TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE
  ON public.community_event_rsvps TO authenticated;
GRANT SELECT ON public.community_polls TO authenticated;
GRANT SELECT ON public.community_post_comments TO authenticated;
GRANT SELECT ON public.community_post_likes TO authenticated;

CREATE OR REPLACE FUNCTION public.create_community_poll(
  p_community_id uuid,
  p_question text,
  p_options text[],
  p_ends_at timestamptz
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_user_id uuid := auth.uid();
  v_circle_name text;
  v_author_name text;
  v_author_avatar text;
  v_post_id uuid;
  v_poll_id uuid;
BEGIN
  IF v_user_id IS NULL OR NOT public.is_current_member_active() THEN
    RAISE EXCEPTION 'An active account is required to create a poll.'
      USING errcode = '42501';
  END IF;
  IF NOT public.is_community_member(p_community_id) THEN
    RAISE EXCEPTION 'Join this community before creating a poll.'
      USING errcode = '42501';
  END IF;
  IF p_question IS NULL OR char_length(btrim(p_question)) NOT BETWEEN 1 AND 120
     OR p_options IS NULL OR cardinality(p_options) NOT BETWEEN 2 AND 8
     OR EXISTS (
       SELECT 1 FROM unnest(p_options) AS option_row(option_text)
       WHERE option_text IS NULL
          OR char_length(btrim(option_text)) NOT BETWEEN 1 AND 120
     )
     OR p_ends_at IS NULL OR p_ends_at <= pg_catalog.now() THEN
    RAISE EXCEPTION 'Check the poll question, options, and end time.'
      USING errcode = '22023';
  END IF;

  SELECT c.name INTO v_circle_name
  FROM public.communities c
  WHERE c.id = p_community_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Community not found.' USING errcode = 'P0002';
  END IF;

  SELECT
    COALESCE(NULLIF(btrim(p.full_name), ''), NULLIF(btrim(p.first_name), ''), 'VYOM Member'),
    COALESCE(p.avatar_url, '')
  INTO v_author_name, v_author_avatar
  FROM public.profiles p
  WHERE p.id = v_user_id;

  INSERT INTO public.community_posts (
    user_id,
    author_name,
    author_avatar,
    community_id,
    circle_name,
    title,
    content,
    tags,
    post_type
  )
  VALUES (
    v_user_id,
    COALESCE(v_author_name, 'VYOM Member'),
    COALESCE(v_author_avatar, ''),
    p_community_id,
    v_circle_name,
    btrim(p_question),
    'Cast your vote and let the circle know your perspective.',
    ARRAY['poll']::text[],
    'question'
  )
  RETURNING id INTO v_post_id;

  INSERT INTO public.community_polls (
    community_id,
    created_by,
    question,
    options,
    allow_multiple,
    ends_at,
    post_id
  )
  VALUES (
    p_community_id,
    v_user_id,
    btrim(p_question),
    ARRAY(SELECT btrim(option_text) FROM unnest(p_options) AS option_row(option_text)),
    false,
    p_ends_at,
    v_post_id
  )
  RETURNING id INTO v_poll_id;

  RETURN jsonb_build_object(
    'post_id', v_post_id,
    'poll_id', v_poll_id,
    'status', 'published'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.create_community_poll(uuid, text, text[], timestamptz)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_community_poll(uuid, text, text[], timestamptz)
  TO authenticated;

DROP POLICY IF EXISTS "Members can create their own community posts"
  ON public.community_posts;
CREATE POLICY "Members can create their own community posts"
  ON public.community_posts
  FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND public.is_current_member_active()
    AND (
      community_id IS NULL
      OR public.is_community_member(community_id)
    )
  );
